import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:supabase_flutter/supabase_flutter.dart';

class RemotePeerState {
  RemotePeerState({
    required this.peerId,
    required this.name,
    required this.renderer,
  });

  final String peerId;
  final String name;
  final RTCVideoRenderer renderer;
  int progress = 0;
  bool hasVideo = false;
}

class MultiplayerService {
  MultiplayerService({
    required this.roomCode,
    required this.isHost,
    required this.playerName,
  }) : peerId =
            '${DateTime.now().microsecondsSinceEpoch}_${Random().nextInt(9999)}';

  final String roomCode;
  final bool isHost;
  final String playerName;
  final String peerId;

  static bool get isConfigured {
    const url = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_ANON_KEY');
    return url.isNotEmpty && key.isNotEmpty;
  }

  static bool get isLiveKitConfigured {
    const url = String.fromEnvironment('LIVEKIT_URL');
    const tokenUrl = String.fromEnvironment('LIVEKIT_TOKEN_URL');
    return url.isNotEmpty && tokenUrl.isNotEmpty;
  }

  lk.Room? _lkRoom;
  RealtimeChannel? _channel;
  MediaStream? localStream;
  final RTCVideoRenderer localRenderer = RTCVideoRenderer();

  final Map<String, RTCPeerConnection> _pcs = {};
  final Map<String, RemotePeerState> _peers = {};
  final Map<String, List<RTCIceCandidate>> _pendingCandidates = {};
  final Map<String, bool> _remoteDescSet = {};

  final ValueNotifier<int> peersVersion = ValueNotifier(0);
  final ValueNotifier<String> connectionStatus = ValueNotifier('Connecting...');
  final ValueNotifier<String?> remoteActivity = ValueNotifier(null);
  final ValueNotifier<bool> startRequestedByRemote = ValueNotifier(false);
  final ValueNotifier<bool> gameStarted = ValueNotifier(false);
  final ValueNotifier<bool> gameStopped = ValueNotifier(false);

  List<RemotePeerState> get remotePeers => _peers.values.toList();
  bool get hasRemotePeers => _peers.isNotEmpty;

  Future<void> initRenderers() async {
    await localRenderer.initialize();
  }

  Future<String?> startLocalMedia() async {
    try {
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': {
          'facingMode': 'user',
          'width': {'ideal': 1920},
          'height': {'ideal': 1080},
        },
      });
      localStream = stream;
      localRenderer.srcObject = stream;
      return null;
    } catch (e) {
      return 'Camera/Mic unavailable: $e';
    }
  }

  Future<void> connectSignaling() async {
    if (!isConfigured) {
      connectionStatus.value = 'Supabase keys missing';
      return;
    }
    final client = Supabase.instance.client;
    _channel = client.channel(
      'room:$roomCode',
      opts: const RealtimeChannelConfig(self: false),
    );

    _channel!
        .onBroadcast(
          event: 'signal',
          callback: (payload) => _handleSignal(payload),
        )
        .subscribe((status, [error]) async {
      if (status == RealtimeSubscribeStatus.subscribed) {
        connectionStatus.value = 'Connected';
        _send('peer_joined', {'name': playerName});
        await _connectLiveKitIfConfigured();
      } else if (status == RealtimeSubscribeStatus.channelError) {
        connectionStatus.value = 'Connection error: $error';
      }
    });
  }

  Future<void> _connectLiveKitIfConfigured() async {
    if (!isLiveKitConfigured) return;
    try {
      const lkUrl = String.fromEnvironment('LIVEKIT_URL');
      const tokenEndpoint = String.fromEnvironment('LIVEKIT_TOKEN_URL');
      final uri = Uri.parse(tokenEndpoint).replace(
        queryParameters: {
          'room': roomCode,
          'identity': peerId,
          'name': playerName,
        },
      );
      final resp = await http.get(uri);
      if (resp.statusCode != 200) return;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final token = data['token'] as String?;
      if (token == null || token.isEmpty) return;

      _lkRoom = lk.Room();
      await _lkRoom!.connect(lkUrl, token);
      await _lkRoom!.localParticipant?.setCameraEnabled(true);
      await _lkRoom!.localParticipant?.setMicrophoneEnabled(true);
      peersVersion.value++;
    } catch (_) {
      // Fallback to WebRTC peer-to-peer if LiveKit token fetch fails
    }
  }

  Future<RTCPeerConnection> _getOrCreatePc(String remoteId, String remoteName) async {
    if (_pcs.containsKey(remoteId)) return _pcs[remoteId]!;

    final renderer = RTCVideoRenderer();
    await renderer.initialize();
    _peers[remoteId] = RemotePeerState(
      peerId: remoteId,
      name: remoteName,
      renderer: renderer,
    );

    final pc = await createPeerConnection({
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
        {'urls': 'stun:stun1.l.google.com:19302'},
        {
          'urls': 'turn:openrelay.metered.ca:80',
          'username': 'openrelayproject',
          'credential': 'openrelayproject',
        },
        {
          'urls': 'turn:openrelay.metered.ca:443',
          'username': 'openrelayproject',
          'credential': 'openrelayproject',
        },
      ],
    });

    if (localStream != null) {
      for (final track in localStream!.getTracks()) {
        await pc.addTrack(track, localStream!);
      }
    }

    pc.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        _peers[remoteId]?.renderer.srcObject = event.streams.first;
        _peers[remoteId]?.hasVideo = true;
        peersVersion.value++;
      }
    };

    pc.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate != null) {
        _send('ice', {
          'to': remoteId,
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        });
      }
    };

    _pcs[remoteId] = pc;
    peersVersion.value++;
    return pc;
  }

  Future<void> _handleSignal(Map<String, dynamic> payload) async {
    final inner = (payload['payload'] is Map<String, dynamic>)
        ? payload['payload'] as Map<String, dynamic>
        : payload;
    final type = inner['type'] as String?;
    final fromId = inner['from'] as String?;
    final data = inner['data'] as Map<String, dynamic>? ?? {};
    final toId = data['to'] as String?;

    if (fromId == null || fromId == peerId) return;
    if (toId != null && toId != peerId) return;

    switch (type) {
      case 'peer_joined':
        final remoteName = data['name'] as String? ?? 'Player';
        final pc = await _getOrCreatePc(fromId, remoteName);
        final offer = await pc.createOffer();
        await pc.setLocalDescription(offer);
        _send('offer', {
          'to': fromId,
          'name': playerName,
          'sdp': offer.sdp,
          'type': offer.type,
        });
        break;
      case 'offer':
        final remoteName = data['name'] as String? ?? 'Player';
        final pc = await _getOrCreatePc(fromId, remoteName);
        await pc.setRemoteDescription(
          RTCSessionDescription(data['sdp'] as String?, data['type'] as String?),
        );
        _remoteDescSet[fromId] = true;
        for (final c in _pendingCandidates[fromId] ?? <RTCIceCandidate>[]) {
          await pc.addCandidate(c);
        }
        _pendingCandidates.remove(fromId);
        final answer = await pc.createAnswer();
        await pc.setLocalDescription(answer);
        _send('answer', {
          'to': fromId,
          'sdp': answer.sdp,
          'type': answer.type,
        });
        break;
      case 'answer':
        final pc = _pcs[fromId];
        if (pc == null) return;
        await pc.setRemoteDescription(
          RTCSessionDescription(data['sdp'] as String?, data['type'] as String?),
        );
        _remoteDescSet[fromId] = true;
        for (final c in _pendingCandidates[fromId] ?? <RTCIceCandidate>[]) {
          await pc.addCandidate(c);
        }
        _pendingCandidates.remove(fromId);
        break;
      case 'ice':
        final candidate = RTCIceCandidate(
          data['candidate'] as String?,
          data['sdpMid'] as String?,
          data['sdpMLineIndex'] as int?,
        );
        if (_remoteDescSet[fromId] == true && _pcs[fromId] != null) {
          await _pcs[fromId]!.addCandidate(candidate);
        } else {
          _pendingCandidates.putIfAbsent(fromId, () => []).add(candidate);
        }
        break;
      case 'start_request':
        startRequestedByRemote.value = true;
        break;
      case 'start_accept':
        gameStarted.value = true;
        break;
      case 'progress':
        final peer = _peers[fromId];
        if (peer != null) {
          peer.progress = data['percent'] as int? ?? 0;
          peersVersion.value++;
        }
        final act = data['activity'] as String?;
        if (act != null) remoteActivity.value = act;
        break;
      case 'stop_game':
        gameStopped.value = true;
        await dispose();
        break;
    }
  }

  void _send(String type, Map<String, dynamic> data) {
    _channel?.sendBroadcastMessage(
      event: 'signal',
      payload: {'type': type, 'from': peerId, 'data': data},
    );
  }

  void sendStartRequest() => _send('start_request', {'by': playerName});

  void sendStartAccept() {
    _send('start_accept', {'by': playerName});
    gameStarted.value = true;
  }

  void sendProgress(int percent, String activity) {
    _send('progress', {'percent': percent, 'activity': activity});
  }

  Future<void> sendStopGame() async {
    _send('stop_game', {'by': playerName});
    gameStopped.value = true;
    await dispose();
  }

  void toggleMic(bool enabled) {
    for (final t in localStream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = enabled;
    }
  }

  void toggleCamera(bool enabled) {
    for (final t in localStream?.getVideoTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = enabled;
    }
  }

  Future<void> dispose() async {
    await _lkRoom?.disconnect();
    await _lkRoom?.dispose();
    _lkRoom = null;
    await _channel?.unsubscribe();
    _channel = null;
    for (final pc in _pcs.values) {
      await pc.close();
    }
    _pcs.clear();
    for (final peer in _peers.values) {
      peer.renderer.srcObject = null;
      await peer.renderer.dispose();
    }
    _peers.clear();
    localRenderer.srcObject = null;
    await localStream?.dispose();
    localStream = null;
    await localRenderer.dispose();
  }
}
