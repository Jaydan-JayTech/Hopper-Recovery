import 'package:path/path.dart' as p;

import 'bytes.dart';

enum MediaType {
  video('Video', 'Video'),
  photo('Photo', 'Photos'),
  audio('Sound', 'Audio');

  const MediaType(this.label, this.folder);
  final String label;

  /// Folder name inside the recovered shoot. Same names as Hopper uses.
  final String folder;
}

enum FoundState {
  /// Nothing suggests a problem.
  whole,

  /// Some of it was written over, cut off, or may be mixed with another file.
  part,

  /// The camera never finished the file (battery died, card pulled out).
  unfinished,
}

/// A lost file Hopper Recovery found on the card copy.
class FoundFile {
  FoundFile({
    required this.name,
    required this.type,
    required this.offset,
    required this.length,
    required this.fromList,
    this.date,
    this.state = FoundState.whole,
    this.note = '',
  });

  /// Its old name if the card still remembers it, otherwise "Found 0001.MP4".
  String name;
  final MediaType type;

  /// Where it starts in the card copy, and how long it is.
  final int offset;
  final int length;

  /// True if it came from the card's own list of deleted files (so it has its
  /// real name), false if it was found by searching every part of the card.
  final bool fromList;
  final DateTime? date;
  FoundState state;
  String note;
  bool selected = true;

  // Filled in when it's saved.
  String? savedPath;

  /// The saved copy was read back and matches the card copy byte for byte.
  bool? copyMatches;

  /// 'opens', 'won’t open', or null if it couldn't be tested (no FFmpeg).
  String? opens;

  String get extension => p.extension(name).replaceFirst('.', '').toUpperCase();
  String get sizeLabel => formatBytes(length);
  int get end => offset + length;
}

const _video = {'MP4', 'MOV', 'MXF', 'MTS', 'M2TS', 'AVI', 'CRM', 'BRAW', 'R3D', 'LRV', 'INSV', '360'};
const _photo = {'JPG', 'JPEG', 'HEIC', 'HIF', 'HEIF', 'ARW', 'CR2', 'CR3', 'NEF', 'NRW', 'RAF', 'DNG', 'ORF', 'RW2', 'PNG', 'GPR'};
const _audio = {'WAV', 'BWF', 'MP3', 'M4A', 'AAC', 'AIF', 'AIFF', 'FLAC'};

/// Which kind of media a file name is, or null for anything else (sidecars, etc.).
MediaType? mediaTypeOf(String name) {
  final ext = p.extension(name).replaceFirst('.', '').toUpperCase();
  if (_video.contains(ext)) return MediaType.video;
  if (_photo.contains(ext)) return MediaType.photo;
  if (_audio.contains(ext)) return MediaType.audio;
  return null;
}
