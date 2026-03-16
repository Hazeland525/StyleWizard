import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

/// Streams raw PCM audio (16-bit signed little-endian, 24 kHz mono)
/// from Gemini's native audio output to the device speaker.
///
/// KEY FIX: ensureStreamAlive() is called before every chunk.
/// SoLoud auto-kills the handle when the buffer drains between turns,
/// so we cannot rely on a "started" flag — we always re-check validity.
class AudioOutput {
  bool _initialized = false;
  AudioSource? _stream;
  SoundHandle? _handle;

  // Debug counters
  int _chunksReceived = 0;
  int _bytesReceived = 0;
  int _streamsCreated = 0;

  // Tracks when the last chunk was fed to SoLoud.
  // After a long gap (e.g. 38s image generation), SoLoud drains the buffer
  // and stops the voice internally — but getIsValidVoiceHandle() still
  // returns true because the handle object lives in memory. We detect this
  // by checking elapsed time and forcing a fresh stream recreate.
  DateTime _lastChunkTime = DateTime.fromMillisecondsSinceEpoch(0);

  static const int _sampleRate = 24000;
  static const Channels _channels = Channels.mono;
  static const BufferType _format = BufferType.s16le;

  Future<void> init() async {
    if (_initialized) return;
    try {
      await SoLoud.instance.init(
        sampleRate: _sampleRate,
        channels: _channels,
      );
      _initialized = true;
      debugPrint('[Audio] SoLoud initialized ✓ (${_sampleRate}Hz mono)');
    } catch (e) {
      debugPrint('[Audio] init error — $e');
    }
  }

  Future<void> dispose() async {
    await stopStream();
    if (_initialized) {
      try {
        await SoLoud.instance.disposeAllSources();
        SoLoud.instance.deinit();
      } catch (_) {}
      _initialized = false;
    }
    debugPrint('[Audio] disposed — total chunks: $_chunksReceived, bytes: $_bytesReceived, streams created: $_streamsCreated');
  }

  /// Checks if the SoLoud handle is still valid and recreates the stream if not.
  /// Must be called before every addChunk() call — the handle can die silently
  /// when the PCM buffer drains between AI turns.
  Future<void> ensureStreamAlive() async {
    if (!_initialized || !SoLoud.instance.isInitialized) return;

    // If it has been >3 s since the last audio chunk, SoLoud has silently
    // stopped the voice even though getIsValidVoiceHandle() still returns
    // true (the handle object exists but the playback engine is done).
    // Force a recreate so new audio isn't pushed into a dead stream.
    final gapMs = DateTime.now().difference(_lastChunkTime).inMilliseconds;
    if (gapMs > 3000 && _stream != null) {
      debugPrint('[Audio] Stream stale after ${gapMs}ms gap — forcing recreate');
      _stream = null;
      _handle = null;
    }

    final handleValid = _handle != null &&
        SoLoud.instance.getIsValidVoiceHandle(_handle!);

    if (_stream != null && handleValid) {
      return; // stream is healthy — fast path
    }

    // Stream is dead or never started — recreate
    _streamsCreated++;
    debugPrint('[Audio] Creating stream #$_streamsCreated (handle was ${handleValid ? "valid" : "dead/null"})');

    _stream = SoLoud.instance.setBufferStream(
      bufferingType: BufferingType.released,
      bufferingTimeNeeds: 0,
      sampleRate: _sampleRate,
      channels: _channels,
      format: _format,
    );

    if (_stream != null) {
      _handle = await SoLoud.instance.play(_stream!);
      debugPrint('[Audio] Stream #$_streamsCreated playing ✓ handle=$_handle');
    } else {
      debugPrint('[Audio] ERROR: setBufferStream returned null');
    }
  }

  /// Feed incoming PCM bytes into the running buffer immediately.
  void addChunk(Uint8List bytes) {
    if (_stream == null || !SoLoud.instance.isInitialized) {
      debugPrint('[Audio] addChunk skipped — stream null or SoLoud not ready');
      return;
    }
    _chunksReceived++;
    _bytesReceived += bytes.length;

    // Log every 10th chunk to avoid flooding, plus always log the first 3
    if (_chunksReceived <= 3 || _chunksReceived % 10 == 0) {
      final ms = (bytes.length / 2 / _sampleRate * 1000).round();
      debugPrint('[Audio] chunk #$_chunksReceived: ${bytes.length}B (~${ms}ms audio) total=${_bytesReceived}B');
    }

    _lastChunkTime = DateTime.now();
    SoLoud.instance.addAudioDataStream(_stream!, bytes);
  }

  /// Push ~400ms of silence into the buffer at the end of each turn.
  ///
  /// Gemini splits one "thought" across multiple rapid sub-turns (e.g. "Hello
  /// there!" / "What's the occasion?").  Without this bridge, the PCM buffer
  /// fully drains between sub-turns and SoLoud pauses playback — causing the
  /// audible stutter.  The silence bytes keep the buffer alive so the next
  /// turn's audio can flow in without a gap.
  void signalTurnEnd() {
    debugPrint('[Audio] turn end — chunks: $_chunksReceived, bytes: $_bytesReceived — injecting silence bridge');
    if (_stream == null || !SoLoud.instance.isInitialized) return;

    // 400 ms × 24 000 samples/s × 2 bytes/sample = 19 200 bytes of zeros
    const silenceBytes = 19200;
    final silence = Uint8List(silenceBytes);
    SoLoud.instance.addAudioDataStream(_stream!, silence);
  }

  /// Hard-stops audio immediately (session end or user interrupt).
  Future<void> stopStream() async {
    final s = _stream;
    final h = _handle;
    _stream = null;
    _handle = null;

    if (!SoLoud.instance.isInitialized) return;
    try {
      if (s != null) SoLoud.instance.setDataIsEnded(s);
      if (h != null && SoLoud.instance.getIsValidVoiceHandle(h)) {
        await SoLoud.instance.stop(h);
      }
      debugPrint('[Audio] stream stopped');
    } catch (e) {
      debugPrint('[Audio] stopStream error — $e');
    }
  }

  // Keep for backward compatibility — now delegates to ensureStreamAlive
  Future<void> playStream() => ensureStreamAlive();
}
