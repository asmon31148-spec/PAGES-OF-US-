class StrokePoint {
  final double x;
  final double y;

  StrokePoint(this.x, this.y);

  Map<String, dynamic> toJson() => {
        'x': double.parse(x.toStringAsFixed(4)),
        'y': double.parse(y.toStringAsFixed(4)),
      };

  factory StrokePoint.fromJson(Map<String, dynamic> json) => StrokePoint(
        (json['x'] as num).toDouble(),
        (json['y'] as num).toDouble(),
      );
}

class DrawingStroke {
  final List<StrokePoint> points;
  final int colorValue;
  final double strokeWidth;
  final String tool; // 'pen', 'stardust', 'eraser'
  final bool isPartner;
  final String? senderId;
  final DateTime? createdAt;

  double get width => strokeWidth;

  DrawingStroke({
    required this.points,
    required this.colorValue,
    this.strokeWidth = 3.0,
    this.tool = 'pen',
    this.isPartner = false,
    this.senderId,
    this.createdAt,
  });

  DrawingStroke copyWith({
    List<StrokePoint>? points,
    int? colorValue,
    double? strokeWidth,
    String? tool,
    bool? isPartner,
    String? senderId,
    DateTime? createdAt,
  }) =>
      DrawingStroke(
        points: points ?? this.points,
        colorValue: colorValue ?? this.colorValue,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        tool: tool ?? this.tool,
        isPartner: isPartner ?? this.isPartner,
        senderId: senderId ?? this.senderId,
        createdAt: createdAt ?? this.createdAt,
      );

  Map<String, dynamic> toJson() {
    List<StrokePoint> toSerialize = points;
    if (points.length > 120) {
      final step = (points.length / 120.0).ceil();
      final sampled = <StrokePoint>[];
      for (int i = 0; i < points.length; i += step) {
        sampled.add(points[i]);
      }
      if (sampled.last != points.last) {
        sampled.add(points.last);
      }
      toSerialize = sampled;
    }
    return {
      'points': toSerialize.map((p) => p.toJson()).toList(),
      'color': colorValue,
      'width': strokeWidth,
      'tool': tool,
      if (senderId != null) 'senderId': senderId,
      if (createdAt != null) 'createdAt': createdAt!.toUtc().toIso8601String(),
    };
  }

  factory DrawingStroke.fromJson(Map<String, dynamic> json, {bool isPartner = false, String? currentUserId}) {
    final rawPoints = json['points'] as List? ?? [];
    final sender = json['senderId']?.toString();
    final effectiveIsPartner = isPartner || (currentUserId != null && sender != null && sender != currentUserId);
    final rawCreatedAt = json['createdAt']?.toString();
    return DrawingStroke(
      points: rawPoints
          .map((p) => StrokePoint.fromJson(Map<String, dynamic>.from(p as Map)))
          .toList(),
      colorValue: (json['color'] as num?)?.toInt() ?? 0xFFE2847A,
      strokeWidth: (json['width'] as num?)?.toDouble() ?? 3.0,
      tool: json['tool']?.toString() ?? 'pen',
      isPartner: effectiveIsPartner,
      senderId: sender,
      createdAt: rawCreatedAt != null ? DateTime.tryParse(rawCreatedAt) : null,
    );
  }
}
