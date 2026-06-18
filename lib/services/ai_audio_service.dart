import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

enum AiAudioLanguage {
  tamil('ta', 'Tamil', 'Tamil AI Audio'),
  hindi('hi', 'Hindi', 'Hindi AI Audio'),
  english('en', 'English', 'English AI Audio');

  const AiAudioLanguage(this.code, this.label, this.trackLabel);

  final String code;
  final String label;
  final String trackLabel;

  static AiAudioLanguage fromCode(String code) {
    return AiAudioLanguage.values.firstWhere(
      (language) => language.code == code,
      orElse: () => AiAudioLanguage.english,
    );
  }
}

class AiAudioTrack {
  const AiAudioTrack({
    required this.language,
    required this.label,
    required this.filePath,
  });

  factory AiAudioTrack.fromJson(Map<String, dynamic> json) {
    final language = AiAudioLanguage.fromCode(json['language'] as String? ?? 'en');
    return AiAudioTrack(
      language: language,
      label: json['label'] as String? ?? language.trackLabel,
      filePath: json['file_path'] as String? ?? '',
    );
  }

  final AiAudioLanguage language;
  final String label;
  final String filePath;
}

class AiAudioJobStatus {
  const AiAudioJobStatus({
    required this.status,
    required this.stage,
    required this.progress,
    this.track,
    this.error,
  });

  factory AiAudioJobStatus.fromJson(Map<String, dynamic> json) {
    final result = json['result'];
    return AiAudioJobStatus(
      status: json['status'] as String? ?? 'unknown',
      stage: json['stage'] as String? ?? 'Generating audio...',
      progress: (json['progress'] as num?)?.toInt() ?? 0,
      track: result is Map<String, dynamic> ? AiAudioTrack.fromJson(result) : null,
      error: json['error'] as String?,
    );
  }

  final String status;
  final String stage;
  final int progress;
  final AiAudioTrack? track;
  final String? error;

  bool get isComplete => status == 'completed';
  bool get isFailed => status == 'failed';
}

class AiAudioService {
  AiAudioService({this.baseUrl = 'http://127.0.0.1:8000'});

  final String baseUrl;

  Future<void> checkBackend() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 4));
      if (response.statusCode != 200) {
        throw const SocketException('Backend health check failed.');
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['ffmpeg'] != true) {
        throw const SocketException('FFmpeg is not available to the backend.');
      }
    } on TimeoutException {
      throw const SocketException('AI audio backend did not respond.');
    }
  }

  Future<List<AiAudioTrack>> listTracks(String videoPath) async {
    final uri = Uri.parse('$baseUrl/audio-tracks').replace(
      queryParameters: {'video_path': videoPath},
    );
    final response = await http.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw SocketException(_errorMessage(response, 'Could not load audio tracks.'));
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final tracks = body['tracks'] as List<dynamic>? ?? const [];
    return tracks
        .whereType<Map<String, dynamic>>()
        .map(AiAudioTrack.fromJson)
        .where((track) => track.filePath.isNotEmpty)
        .toList();
  }

  Stream<AiAudioJobStatus> generateTrack({
    required String videoPath,
    required AiAudioLanguage language,
  }) async* {
    await checkBackend();
    final response = await http
        .post(
          Uri.parse('$baseUrl/audio-tracks/generate'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'video_path': videoPath,
            'language': language.code,
          }),
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode >= 400) {
      throw SocketException(_errorMessage(response, 'Could not start AI audio generation.'));
    }

    final started = jsonDecode(response.body) as Map<String, dynamic>;
    var status = AiAudioJobStatus.fromJson(started);
    yield status;
    final jobId = started['job_id'] as String?;
    if (status.isComplete || jobId == null) return;

    while (!status.isComplete && !status.isFailed) {
      await Future<void>.delayed(const Duration(seconds: 2));
      final poll = await http
          .get(Uri.parse('$baseUrl/jobs/$jobId'))
          .timeout(const Duration(seconds: 10));
      if (poll.statusCode != 200) {
        throw SocketException(_errorMessage(poll, 'Could not read generation progress.'));
      }
      status = AiAudioJobStatus.fromJson(jsonDecode(poll.body) as Map<String, dynamic>);
      yield status;
    }
  }

  String _errorMessage(http.Response response, String fallback) {
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return body['detail'] as String? ?? body['error'] as String? ?? fallback;
    } catch (_) {
      return fallback;
    }
  }
}
