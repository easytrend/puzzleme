import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../models/puzzle_models.dart';
import '../services/gallery_service.dart';
import '../services/multiplayer_service.dart';
import '../theme/app_theme.dart';

class MultiplayerStartPayload {
  const MultiplayerStartPayload({
    required this.image,
    required this.service,
    required this.renderer,
    required this.stream,
    required this.stopMedia,
  });

  final AuthorisedImage? image;
  final MultiplayerService? service;
  final RTCVideoRenderer? renderer;
  final MediaStream? stream;
  final VoidCallback stopMedia;
}

class MultiplayerLobbyScreen extends StatefulWidget {
  const MultiplayerLobbyScreen({
    super.key,
    required this.playerName,
    required this.galleryService,
    required this.onStartSharedPuzzle,
    this.initialRoomCode,
  });

  final String playerName;
  final GalleryService galleryService;
  final ValueChanged<MultiplayerStartPayload> onStartSharedPuzzle;
  final String? initialRoomCode;

  @override
  State<MultiplayerLobbyScreen> createState() => _MultiplayerLobbyScreenState();
}

class _MultiplayerLobbyScreenState extends State<MultiplayerLobbyScreen> {
  final TextEditingController _codeController = TextEditingController();
  MultiplayerService? _service;
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();

  MediaStream? _localStream;
  bool _rendererInitialized = false;
  String? _mediaError;

  String? _roomCode;
  bool _isHost = true;
  int _playerCount = 2;
  AuthorisedImage? _selectedImage;
  bool _micEnabled = true;
  bool _cameraEnabled = true;
  bool _speakerEnabled = true;
  bool _localReady = false;
  bool _handedOffToGame = false;
  Timer? _readyHeartbeat;

  static final Set<String> _expiredRooms = {};

  @override
  void initState() {
    super.initState();
    _initRenderer();
    if (widget.initialRoomCode != null && widget.initialRoomCode!.isNotEmpty) {
      if (_expiredRooms.contains(widget.initialRoomCode)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('This game link has expired.')),
            );
            Navigator.of(context).pop();
          }
        });
        return;
      }
      _roomCode = widget.initialRoomCode;
      _isHost = false;
      _startRoomSession();
    }
  }

  Future<void> _startRoomSession() async {
    _service = MultiplayerService(
      roomCode: _roomCode!,
      isHost: _isHost,
      playerName: widget.playerName,
    );
    await _service!.initRenderers();
    final err = await _service!.startLocalMedia();
    if (err != null && mounted) {
      setState(() => _mediaError = err);
    }
    _service!.gameStarted.addListener(_onRemoteGameStarted);
    _service!.startRequestedByRemote.addListener(_onRemoteStartRequest);
    _service!.peersVersion.addListener(_onRemoteStartRequest);
    _service!.connectionStatus.addListener(_onRemoteStartRequest);
    await _service!.connectSignaling();
    if (mounted) setState(() {});
  }

  void _onRemoteStartRequest() {
    if (mounted) setState(() {});
  }

  void _onRemoteGameStarted() {
    if (_service?.gameStarted.value == true && mounted && !_handedOffToGame) {
      _launchIntoGame();
    }
  }

  void _launchIntoGame() {
    if (_selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please choose an image from your device first.')),
      );
      return;
    }
    _handedOffToGame = true;
    widget.onStartSharedPuzzle(
      MultiplayerStartPayload(
        image: _selectedImage,
        service: _service,
        renderer: _service?.localRenderer ?? (_rendererInitialized ? _localRenderer : null),
        stream: _service?.localStream ?? _localStream,
        stopMedia: () {
          if (_roomCode != null) _expiredRooms.add(_roomCode!);
          _service?.dispose();
          _stopLocalMedia();
          _localRenderer.dispose();
        },
      ),
    );
  }

  Future<void> _initRenderer() async {
    await _localRenderer.initialize();
    if (mounted) {
      setState(() => _rendererInitialized = true);
    }
  }

  Future<void> _startLocalMedia() async {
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
      _localStream = stream;
      _localRenderer.srcObject = stream;
      if (mounted) {
        setState(() => _mediaError = null);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _mediaError = 'Camera/Mic unavailable: $e');
      }
    }
  }

  Future<void> _stopLocalMedia() async {
    _localRenderer.srcObject = null;
    await _localStream?.dispose();
    _localStream = null;
  }

  void _toggleMic() {
    final next = !_micEnabled;
    for (final track in _localStream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = next;
    }
    setState(() => _micEnabled = next);
  }

  void _toggleCamera() {
    final next = !_cameraEnabled;
    for (final track in _localStream?.getVideoTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = next;
    }
    setState(() => _cameraEnabled = next);
  }

  @override
  void dispose() {
    _readyHeartbeat?.cancel();
    _codeController.dispose();
    if (!_handedOffToGame) {
      _stopLocalMedia();
      _localRenderer.dispose();
    }
    super.dispose();
  }

  void _createRoom() {
    final code = (100000 + Random().nextInt(900000)).toString();
    setState(() {
      _roomCode = code;
      _isHost = true;
    });
    _startRoomSession();
  }

  void _joinRoom() {
    final code = _codeController.text.trim();
    if (code.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid room code.')),
      );
      return;
    }
    setState(() {
      _roomCode = code;
      _isHost = false;
    });
    _startRoomSession();
  }

  Future<void> _pickImage() async {
    final picked = await widget.galleryService.pickSingleImage();
    if (picked != null && mounted) {
      setState(() => _selectedImage = picked);
    }
  }

  String get _inviteLink {
    final base = kIsWeb ? Uri.base.origin : 'https://puzzleme-ecru.vercel.app';
    return '$base/join/$_roomCode';
  }

  Future<void> _copyInviteLink() async {
    final link = _inviteLink;
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Invite link copied: $link')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Multiplayer')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _roomCode == null ? _buildJoinOrCreate() : _buildRoomView(),
        ),
      ),
    );
  }

  Widget _buildJoinOrCreate() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.groups_rounded, size: 64, color: AppTheme.electricBlue),
              const SizedBox(height: 16),
              const Text(
                'Play Together',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                value: _playerCount,
                decoration: const InputDecoration(
                  labelText: 'Number of Players',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('Single Player (1)')),
                  DropdownMenuItem(value: 2, child: Text('2 Players')),
                  DropdownMenuItem(value: 3, child: Text('3 Players')),
                  DropdownMenuItem(value: 4, child: Text('4 Players')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _playerCount = v);
                },
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _createRoom,
                icon: const Icon(Icons.add_box_rounded),
                label: const Text('Create Room'),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _codeController,
                decoration: const InputDecoration(
                  labelText: 'Room Code',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _joinRoom,
                icon: const Icon(Icons.login_rounded),
                label: const Text('Join Room'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoomView() {
    final inviteLink = _inviteLink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Room: $_roomCode ($_playerCount P)',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Status: ${_service?.connectionStatus.value ?? 'Connecting...'} • Peers: ${_service?.remotePeers.length ?? 0}',
                          style: TextStyle(
                            fontSize: 12,
                            color: _service?.connectionStatus.value == 'Connected'
                                ? AppTheme.successGreen
                                : Colors.orangeAccent,
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: () async {
                        await _stopLocalMedia();
                        if (mounted) setState(() => _roomCode = null);
                      },
                      child: const Text('Leave'),
                    ),
                  ],
                ),
                if (_playerCount > 1) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Invite: $inviteLink',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppTheme.electricBlue),
                        ),
                      ),
                      IconButton(
                        onPressed: _copyInviteLink,
                        icon: const Icon(Icons.copy_rounded),
                        tooltip: 'Copy Invite Link',
                      ),
                    ],
                  ),
                ],
                if (_mediaError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _mediaError!,
                    style: const TextStyle(color: Colors.orangeAccent, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: _selectedImage != null && !kIsWeb
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(_selectedImage!.path),
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                    ),
                  )
                : const Icon(Icons.image_outlined, color: AppTheme.electricBlue),
            title: Text(_selectedImage?.name ?? 'Select a photo from your device'),
            subtitle: const Text('Creator chooses the puzzle image'),
            trailing: TextButton(
              onPressed: _pickImage,
              child: const Text('Choose Image'),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: GridView.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: _playerCount == 1 ? 1 : 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.2,
            ),
            itemCount: _playerCount,
            itemBuilder: (context, i) {
              final localSlotIndex = _isHost ? 0 : 1;
              final isLocalPlayer = i == localSlotIndex;
              final remotePeers = _service?.remotePeers ?? [];
              final remoteIdx = i < localSlotIndex ? i : i - 1;
              final remotePeer = (!isLocalPlayer && remoteIdx < remotePeers.length)
                  ? remotePeers[remoteIdx]
                  : null;
              final showLocalVideo =
                  isLocalPlayer && _rendererInitialized && _localStream != null && _cameraEnabled;
              final showRemoteVideo = remotePeer != null && remotePeer.hasVideo;
              final slotLabel = isLocalPlayer
                  ? '${widget.playerName} (${_isHost ? 'Host' : 'Player 2'})'
                  : (remotePeer != null ? remotePeer.name : 'Invite Player ${i + 1}');
              return Card(
                clipBehavior: Clip.antiAlias,
                child: showLocalVideo || showRemoteVideo
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          RTCVideoView(
                            showRemoteVideo ? remotePeer!.renderer : _localRenderer,
                            mirror: showLocalVideo,
                            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                          ),
                          Positioned(
                            left: 8,
                            bottom: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                slotLabel,
                                style: const TextStyle(color: Colors.white, fontSize: 12),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isLocalPlayer
                                  ? (_cameraEnabled ? Icons.videocam : Icons.videocam_off)
                                  : (i == 0 ? Icons.person : Icons.person_add_alt_1_rounded),
                              size: 32,
                              color: isLocalPlayer || i == 0 ? AppTheme.successGreen : Colors.grey,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              slotLabel,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            if (!isLocalPlayer && i != 0) ...[
                              const SizedBox(height: 4),
                              TextButton.icon(
                                onPressed: _copyInviteLink,
                                icon: const Icon(Icons.link, size: 16),
                                label: const Text('Share Link'),
                              ),
                            ],
                          ],
                        ),
                      ),
              );
            },
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              onPressed: _toggleMic,
              icon: Icon(_micEnabled ? Icons.mic : Icons.mic_off),
              tooltip: _micEnabled ? 'Mute Mic' : 'Unmute Mic',
            ),
            const SizedBox(width: 12),
            IconButton.filledTonal(
              onPressed: _toggleCamera,
              icon: Icon(_cameraEnabled ? Icons.videocam : Icons.videocam_off),
              tooltip: _cameraEnabled ? 'Turn Off Camera' : 'Turn On Camera',
            ),
            const SizedBox(width: 12),
            IconButton.filledTonal(
              onPressed: () => setState(() => _speakerEnabled = !_speakerEnabled),
              icon: Icon(_speakerEnabled ? Icons.volume_up : Icons.volume_off),
              tooltip: _speakerEnabled ? 'Mute Audio' : 'Unmute Audio',
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_service?.startRequestedByRemote.value == true)
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.successGreen,
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              if (_selectedImage == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Choose your image first to accept!')),
                );
                return;
              }
              _service?.sendStartAccept();
              _launchIntoGame();
            },
            icon: const Icon(Icons.check_circle),
            label: const Text('Accept & Start Together'),
          )
        else ...[
          if (_localReady && _playerCount > 1)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'You are Ready! Waiting for other player(s) to Accept...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.goldAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ElevatedButton.icon(
            onPressed: () {
              if (_selectedImage == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please choose an image from your device first.'),
                  ),
                );
                return;
              }
              if (_playerCount > 1 && !_localReady) {
                setState(() => _localReady = true);
                _service?.sendStartRequest();
                _readyHeartbeat?.cancel();
                _readyHeartbeat = Timer.periodic(
                  const Duration(seconds: 2),
                  (_) => _service?.sendStartRequest(),
                );
                return;
              }
              _launchIntoGame();
            },
            icon: Icon(_localReady ? Icons.hourglass_top : Icons.play_arrow_rounded),
            label: Text(
              _playerCount > 1 && !_localReady
                  ? 'Start'
                  : (_localReady ? 'Waiting for Opponent...' : 'Start Shared Puzzle'),
            ),
          ),
        ],
      ],
    );
  }
}
