import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MultiplayerService {
  MultiplayerService({
    required this.roomCode,
    required this.isHost,
    required this.playerName,
  });

  final String roomCode;
  final bool isHost;
  final String playerName;

  static bool get isConfigured {
    const url = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_ANON_KEY');
    return url.isNotEmpty && key.isNotEmpty;
  }

  RealtimeChannel? _channel;
  RTCPeerConnection? _pc;
  MediaStream? localStream;
  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();

  final ValueNotifier<bool> remoteConnected = ValueNotifier(false);
  final ValueNotifier<int> remoteProgress = ValueNotifier(0);
  final ValueNotifier<String?> remoteActivity = ValueNotifier(null);
  final ValueNotifier<bool> startRequestedByRemote = ValueNotifier(false);
  final ValueNotifier<bool> gameStarted = ValueNotifier(false);
  final ValueNotifier<bool> gameStopped = ValueNotifier(false);
  final List<RTCIceCandidate> _pendingCandidates = [];
  bool _remoteDescriptionSet = false;

  Future<void> initRenderers() async {
    await localRenderer.initialize();
    await remoteRenderer.initialize();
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
    if (!isConfigured) return;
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
        .subscribe((status, [_]) async {
      if (status == RealtimeSubscribeStatus.subscribed) {
        await _createPeerConnection();
        if (!isHost) {
          _send('peer_joined', {'name': playerName});
        }
      }
    });
  }

  Future<void> _createPeerConnection() async {
    if (_pc != null) return;
    _pc = await createPeerConnection({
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
        await _pc!.addTrack(track, localStream!);
      }
    }

    _pc!.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        remoteRenderer.srcObject = event.streams.first;
        remoteConnected.value = true;
      }
    };

    _pc!.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate != null) {
        _send('ice', {
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        });
      }
    };
  }

  Future<void> _handleSignal(Map<String, dynamic> payload) async {
    final type = payload['type'] as String?;
    final data = payload['data'] as Map<String, dynamic>? ?? {};

    switch (type) {
      case 'peer_joined':
        remoteConnected.value = true;
        if (isHost) {
          await _createPeerConnection();
          final offer = await _pc!.createOffer();
          await _pc!.setLocalDescription(offer);
          _send('offer', {'sdp': offer.sdp, 'type': offer.type});
        }
        break;
      case 'offer':
        await _createPeerConnection();
        await _pc!.setRemoteDescription(
          RTCSessionDescription(data['sdp'] as String?, data['type'] as String?),
        );
        _remoteDescriptionSet = true;
        for (final c in _pendingCandidates) {
          await _pc!.addCandidate(c);
        }
        _pendingCandidates.clear();
        final answer = await _pc!.createAnswer();
        await _pc!.setLocalDescription(answer);
        _send('answer', {'sdp': answer.sdp, 'type': answer.type});
        remoteConnected.value = true;
        break;
      case 'answer':
        await _pc?.setRemoteDescription(
          RTCSessionDescription(data['sdp'] as String?, data['type'] as String?),
        );
        _remoteDescriptionSet = true;
        for (final c in _pendingCandidates) {
          await _pc!.addCandidate(c);
        }
        _pendingCandidates.clear();
        break;
      case 'ice':
        final candidate = RTCIceCandidate(
          data['candidate'] as String?,
          data['sdpMid'] as String?,
          data['sdpMLineIndex'] as int?,
        );
        if (_remoteDescriptionSet && _pc != null) {
          await _pc!.addCandidate(candidate);
        } else {
          _pendingCandidates.add(candidate);
        }
        break;
      case 'start_request':
        startRequestedByRemote.value = true;
        break;
      case 'start_accept':
        gameStarted.value = true;
        break;
      case 'progress':
        remoteProgress.value = data['percent'] as int? ?? 0;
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
      payload: {'type': type, 'data': data},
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
    await _channel?.unsubscribe();
    _channel = null;
    await _pc?.close();
    _pc = null;
    localRenderer.srcObject = null;
    remoteRenderer.srcObject = null;
    await localStream?.dispose();
    localStream = null;
    await localRenderer.dispose();
    await remoteRenderer.dispose();
  }
}
