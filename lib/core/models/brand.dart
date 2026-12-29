// Brand yang dimiliki user. Representasi ringan dari entity BrandEntity backend.
class Brand {
  const Brand({
    required this.id,
    required this.name,
    this.description,
    this.industry,
    this.toneOfVoice,
    this.primaryColor,
    this.secondaryColor,
    this.logoUrl,
  });

  final String id;
  final String name;
  final String? description;
  final String? industry;
  final String? toneOfVoice;
  final String? primaryColor;
  final String? secondaryColor;
  final String? logoUrl;

  factory Brand.fromJson(Map<String, dynamic> json) {
    final logoAsset = json['logoAsset'];
    String? logoUrl;
    if (logoAsset is Map<String, dynamic>) {
      final thumb = logoAsset['thumbnailUrl'];
      final url = logoAsset['url'];
      logoUrl = (thumb is String && thumb.isNotEmpty) ? thumb : url as String?;
    }
    return Brand(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      industry: json['industry'] as String?,
      toneOfVoice: json['toneOfVoice'] as String?,
      primaryColor: json['primaryColor'] as String?,
      secondaryColor: json['secondaryColor'] as String?,
      logoUrl: logoUrl,
    );
  }
}
