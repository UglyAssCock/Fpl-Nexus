import 'package:material_ui/material_ui.dart';

/// Neutral two-colour identity per club used for badges and shirts. These are
/// generic primary/secondary colours — no club crests or logos are used.
class TeamStyle {
  const TeamStyle(this.primary, this.secondary);
  final Color primary;
  final Color secondary;

  static const Map<String, TeamStyle> _byShort = {
    'ARS': TeamStyle(Color(0xFFDB0007), Colors.white),
    'AVL': TeamStyle(Color(0xFF670E36), Color(0xFF95BFE5)),
    'BOU': TeamStyle(Color(0xFFDA291C), Color(0xFF111111)),
    'BRE': TeamStyle(Color(0xFFE30613), Colors.white),
    'BHA': TeamStyle(Color(0xFF0057B8), Colors.white),
    'BUR': TeamStyle(Color(0xFF6C1D45), Color(0xFF99D6EA)),
    'CHE': TeamStyle(Color(0xFF034694), Colors.white),
    'CRY': TeamStyle(Color(0xFF1B458F), Color(0xFFC4122E)),
    'EVE': TeamStyle(Color(0xFF003399), Colors.white),
    'FUL': TeamStyle(Colors.white, Color(0xFF111111)),
    'IPS': TeamStyle(Color(0xFF3A64A3), Colors.white),
    'LEE': TeamStyle(Colors.white, Color(0xFF1D428A)),
    'LEI': TeamStyle(Color(0xFF003090), Color(0xFFFDBE11)),
    'LIV': TeamStyle(Color(0xFFC8102E), Colors.white),
    'LUT': TeamStyle(Color(0xFFF78F1E), Color(0xFF002A5C)),
    'MCI': TeamStyle(Color(0xFF6CABDD), Colors.white),
    'MUN': TeamStyle(Color(0xFFDA291C), Colors.white),
    'NEW': TeamStyle(Color(0xFF241F20), Colors.white),
    'NFO': TeamStyle(Color(0xFFDD0000), Colors.white),
    'SHU': TeamStyle(Color(0xFFEE2737), Colors.white),
    'SOU': TeamStyle(Color(0xFFD71920), Colors.white),
    'SUN': TeamStyle(Color(0xFFEB172B), Colors.white),
    'TOT': TeamStyle(Colors.white, Color(0xFF132257)),
    'WAT': TeamStyle(Color(0xFFFBEE23), Color(0xFF111111)),
    'WHU': TeamStyle(Color(0xFF7A263A), Color(0xFF1BB1E7)),
    'WOL': TeamStyle(Color(0xFFFDB913), Color(0xFF231F20)),
    'NOR': TeamStyle(Color(0xFFFFF200), Color(0xFF00A650)),
    'MID': TeamStyle(Color(0xFFE11B22), Colors.white),
    'COV': TeamStyle(Color(0xFF59CBE8), Colors.white),
    'HUL': TeamStyle(Color(0xFFF5A12D), Color(0xFF111111)),
    'WBA': TeamStyle(Color(0xFF122F67), Colors.white),
    'STK': TeamStyle(Color(0xFFE03A3E), Colors.white),
  };

  static const _fallbacks = [
    TeamStyle(Color(0xFF2563EB), Colors.white),
    TeamStyle(Color(0xFF7C3AED), Colors.white),
    TeamStyle(Color(0xFF0D9488), Colors.white),
    TeamStyle(Color(0xFFEA580C), Colors.white),
    TeamStyle(Color(0xFF475569), Colors.white),
  ];

  static TeamStyle of(String shortName) =>
      _byShort[shortName] ?? _fallbacks[shortName.hashCode.abs() % _fallbacks.length];

  /// Goalkeepers wear a contrasting kit.
  static const goalkeeper = TeamStyle(Color(0xFF16C784), Color(0xFF0A2E1E));
}
