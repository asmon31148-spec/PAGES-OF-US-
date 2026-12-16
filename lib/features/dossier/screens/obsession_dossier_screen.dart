import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/services/device_status_service.dart';
import '../../../core/utils/telemetry_math.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/stage_provider.dart';
import '../../../providers/world_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../data/models/secret_whisper.dart';
import 'telemetry_debug_screen.dart';

class DossierPalette {
  final Color bg;
  final Color card;
  final Color heroStart;
  final Color subtleFill;
  final Color accent;
  final Color primaryInk;
  final Color mutedInk;
  final Color softBorder;
  final Color softGreen;
  final Color softBlue;
  final Color softAmber;
  final Color softViolet;
  final Color softBlush;

  const DossierPalette({
    required this.bg,
    required this.card,
    required this.heroStart,
    required this.subtleFill,
    required this.accent,
    required this.primaryInk,
    required this.mutedInk,
    required this.softBorder,
    required this.softGreen,
    required this.softBlue,
    required this.softAmber,
    required this.softViolet,
    required this.softBlush,
  });

  factory DossierPalette.fromTheme(ThemePalette palette, {required bool isDark}) {
    final accent = palette.accentColor;
    final bg = palette.canvasBackground;
    final card = palette.flatSurfaceColor(isDark);
    return DossierPalette(
      bg: bg,
      card: card,
      heroStart: Color.alphaBlend(accent.withValues(alpha: isDark ? 0.16 : 0.08), card),
      subtleFill: palette.subtleFillColor(isDark),
      accent: accent,
      primaryInk: palette.primaryText,
      mutedInk: palette.secondaryText,
      softBorder: palette.crispBorderColor(isDark),
      softGreen: isDark ? const Color(0xFF7CB89E) : const Color(0xFF2E7D5B),
      softBlue: isDark ? const Color(0xFF8AAED6) : const Color(0xFF3B6EA5),
      softAmber: isDark ? const Color(0xFFD9AE74) : const Color(0xFFB3762A),
      softViolet: isDark ? const Color(0xFFC29AD3) : const Color(0xFF7A569E),
      softBlush: accent,
    );
  }

  factory DossierPalette.fromBrightness(bool isDark, {bool isVelvet = false}) {
    if (isVelvet) {
      // Rich obsidian & crimson-velvet romance palette (Velvet ON)
      return const DossierPalette(
        bg: Color(0xFF120A0E),
        card: Color(0xFF1F1117),
        heroStart: Color(0xFF2D1520),
        subtleFill: Color(0xFF28171F),
        accent: Color(0xFFE06C88),
        primaryInk: Color(0xFFF6E6EB),
        mutedInk: Color(0xFFBD96A3),
        softBorder: Color(0x3AE06C88),
        softGreen: Color(0xFF7CB89E),
        softBlue: Color(0xFF8AAED6),
        softAmber: Color(0xFFD9AE74),
        softViolet: Color(0xFFC29AD3),
        softBlush: Color(0xFFEB9CB0),
      );
    }
    if (isDark) {
      // Calm smoked slate palette when Velvet is OFF in dark mode
      return const DossierPalette(
        bg: Color(0xFF14181F),
        card: Color(0xFF1E242E),
        heroStart: Color(0xFF252D3A),
        subtleFill: Color(0xFF242B36),
        accent: Color(0xFF7FA3C7),
        primaryInk: Color(0xFFECF1F7),
        mutedInk: Color(0xFF9BA8BA),
        softBorder: Color(0x287FA3C7),
        softGreen: Color(0xFF7CB89E),
        softBlue: Color(0xFF8AAED6),
        softAmber: Color(0xFFD4B27D),
        softViolet: Color(0xFFA9A2D0),
        softBlush: Color(0xFFB5C4D8),
      );
    }
    return const DossierPalette(
      bg: Color(0xFFFAF3F5), // Warm rose-oat paper
      card: Color(0xFFFFFAFA), // Soft silk cream card
      heroStart: Color(0xFFF3E4E9), // Airy cashmere blush
      subtleFill: Color(0xFFF2E6EA),
      accent: Color(0xFFB46578), // Calm dusty rosewood
      primaryInk: Color(0xFF33262B), // Gentle espresso-plum ink
      mutedInk: Color(0xFF7C666F), // Soft mauve taupe
      softBorder: Color(0x22B46578),
      softGreen: Color(0xFF4B8B70),
      softBlue: Color(0xFF537AA6),
      softAmber: Color(0xFFA67C46),
      softViolet: Color(0xFF7E6599),
      softBlush: Color(0xFFA35D70),
    );
  }
}

class ObsessionDossierScreen extends StatefulWidget {
  const ObsessionDossierScreen({super.key});

  @override
  State<ObsessionDossierScreen> createState() => _ObsessionDossierScreenState();
}

class _ObsessionDossierScreenState extends State<ObsessionDossierScreen> {
  final TextEditingController _whisperCtrl = TextEditingController();
  final MapController _mapController = MapController();
  bool _sendingWhisper = false;
  bool _refreshing = false;
  bool _isSatelliteMap = false;
  bool _showAllWhispers = false;
  bool _useOsmFallback = false;
  int _tileErrorCount = 0;
  bool _mapTilesLoading = true;
  bool _mapLoadFailed = false;
  LatLng? _lastCenteredCoord;
  bool _batteryOptExempt = true;
  bool _healthConnectPermitted = true;
  bool _usageStatsPermitted = true;
  bool _mediaListenerPermitted = true;
  bool _showOfflineMap = false;
  int _selectedTab = 0; // 0: Live Pulse, 1: History & Trails
  bool _showUnlockLog = false;
  List<JourneyPoint>? _snappedTrail;
  StageProvider? _stageProvider;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stageProvider = context.read<StageProvider>();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadPermissionsAndSnapTrail();
      }
    });
  }

  Future<void> _loadPermissionsAndSnapTrail() async {
    final stage = context.read<StageProvider>();
    final world = context.read<WorldProvider>();
    final auth = context.read<AuthProvider>();
    final spaceId = auth.space?.id ?? '';
    final partnerId = auth.partner?.id ?? '';

    // Mode B: Launch on-demand telemetry session for Eyes On You
    if (spaceId.isNotEmpty && partnerId.isNotEmpty) {
      await stage.startDossierTelemetrySession(
        spaceId: spaceId,
        partnerId: partnerId,
      );
    } else {
      await stage.refreshPartnerTelemetryNow();
    }
    await world.refreshPartnerJourneyTrail();

    final exempt = await DeviceStatusService.isIgnoringBatteryOptimizations();
    final hc = await DeviceStatusService.hasHealthConnectPermissions();
    final usg = await DeviceStatusService.hasUsageStatsPermission();
    final media = await DeviceStatusService.hasMediaListenerPermission();
    final snapped = await world.getRoadSnappedPartnerTrail();
    if (!mounted) return;
    setState(() {
      _batteryOptExempt = exempt;
      _healthConnectPermitted = hc;
      _usageStatsPermitted = usg;
      _mediaListenerPermitted = media;
      _snappedTrail = snapped;
    });
  }

  void _openDebugScreen() {
    HapticFeedback.mediumImpact();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const TelemetryDebugScreen()),
    );
  }

  @override
  void dispose() {
    try {
      _stageProvider?.stopDossierTelemetrySession();
    } catch (_) {}
    _whisperCtrl.dispose();
    _mapController.dispose();
    super.dispose();
  }

  String _formatRelativeTime(DateTime? dt) {
    if (dt == null) return 'Unknown';
    final diff = DateTime.now().difference(dt.toLocal());
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ${diff.inMinutes % 60}m ago';
    return DateFormat('MMM d, h:mm a').format(dt.toLocal());
  }

  String _formatExactAndRelative(DateTime? dt) {
    if (dt == null) return 'Not recorded yet';
    final local = dt.toLocal();
    return '${DateFormat('h:mm a').format(local)} (${_formatRelativeTime(local)})';
  }

  String _formatIsoTime(String iso) {
    if (iso.isEmpty) return '';
    try {
      final dt = DateTime.parse(iso).toLocal();
      return DateFormat('h:mm a').format(dt);
    } catch (_) {
      return '';
    }
  }

  String _formatIsoRelative(String iso) {
    if (iso.isEmpty) return '';
    try {
      return _formatRelativeTime(DateTime.parse(iso));
    } catch (_) {
      return '';
    }
  }

  Future<void> _handleRefresh() async {
    setState(() => _refreshing = true);
    HapticFeedback.lightImpact();
    await _loadPermissionsAndSnapTrail();
    if (mounted) setState(() => _refreshing = false);
  }

  Future<void> _openInGoogleMaps(double lat, double lng, String name) async {
    final geoUri = Uri.parse('geo:$lat,$lng?q=$lat,$lng(${Uri.encodeComponent(name)})');
    try {
      if (await launchUrl(geoUri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    final webUri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    try {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _sendWhisper() async {
    final text = _whisperCtrl.text.trim();
    if (text.isEmpty) return;
    final auth = context.read<AuthProvider>();
    final spaceId = auth.space?.id ?? '';
    final user = auth.user;
    if (spaceId.isEmpty || user == null) return;

    setState(() => _sendingWhisper = true);
    HapticFeedback.mediumImpact();
    await context.read<StageProvider>().sendSecretWhisper(
          spaceId: spaceId,
          senderId: user.id,
          senderNickname: user.nickname,
          text: text,
        );
    _whisperCtrl.clear();
    if (mounted) {
      setState(() => _sendingWhisper = false);
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sealed whisper sent — burns after reading 🥀'),
          backgroundColor: Color(0xFF8F5262),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _openAndBurnWhisper(SecretWhisper whisper, String spaceId, String readerId, DossierPalette pal) async {
    if (whisper.isBurned) return;
    final stage = context.read<StageProvider>();
    HapticFeedback.heavyImpact();

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: pal.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: pal.accent.withValues(alpha: 0.4), width: 1.0),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🥀', style: TextStyle(fontSize: 38)),
              const SizedBox(height: 8),
              Text(
                'Whisper from ${whisper.senderNickname}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: pal.primaryInk,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'SINGLE VIEW • BURNS PERMANENTLY ON CLOSE',
                style: TextStyle(
                  fontSize: 9.5,
                  letterSpacing: 1.0,
                  fontWeight: FontWeight.w700,
                  color: pal.accent,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: pal.subtleFill,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: pal.softBorder),
                ),
                child: Text(
                  whisper.text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.45,
                    fontStyle: FontStyle.italic,
                    color: pal.primaryInk,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.local_fire_department_rounded, size: 17),
                  label: const Text(
                    'Read & Burn Forever',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pal.accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (whisper.senderId != readerId) {
      await stage.revealAndBurnWhisper(
        spaceId: spaceId,
        whisperId: whisper.id,
        readerId: readerId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final stage = context.watch<StageProvider>();
    final world = context.watch<WorldProvider>();
    final themeProv = context.watch<ThemeProvider>();

    final user = auth.user;
    final partner = auth.partner;
    final spaceId = auth.space?.id ?? '';
    final partnerName = partner?.nickname ?? 'Partner';
    final telemetry = stage.partnerTelemetry;
    final pLoc = world.partnerLocation;
    final movementState = world.partnerMovementState;
    final journeyPoints = world.partnerJourneyToday;
    final geoEvents = world.geofenceEvents;
    final stayPoints = world.partnerStayPointsToday;
    final weather = world.partnerWeather;

    final isVelvet = themeProv.themeId == 'velvet_noir';
    final useDarkMapTint = themeProv.isDark || isVelvet;
    final pal = DossierPalette.fromTheme(themeProv.currentPalette, isDark: themeProv.isDark);
    final crimson = pal.accent;
    final cardBg = pal.card;

    return SharedLivingThemeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: pal.primaryInk, size: 19),
          onPressed: () => Navigator.pop(context),
        ),
        title: GestureDetector(
          onLongPress: _openDebugScreen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Eyes On You',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: pal.primaryInk,
                  letterSpacing: -0.2,
                ),
              ),
              Text(
                partner != null ? 'Live Dossier • $partnerName' : 'Pair to activate radar',
                style: TextStyle(fontSize: 11, color: pal.mutedInk),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Sync Live Signals',
            icon: _refreshing
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: crimson),
                  )
                : Icon(Icons.refresh_rounded, color: pal.primaryInk, size: 21),
            onPressed: _refreshing ? null : _handleRefresh,
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: crimson,
          backgroundColor: cardBg,
          onRefresh: _handleRefresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Partner Presence Hero + Mutual Consent Toggle
                _buildPartnerHeroCard(
                  partner: partner,
                  partnerName: partnerName,
                  telemetry: partner != null ? telemetry : null,
                  pLoc: partner != null ? pLoc : null,
                  stage: stage,
                  world: world,
                  pal: pal,
                ),

                if (partner != null &&
                    (!_batteryOptExempt ||
                        !_healthConnectPermitted ||
                        !_usageStatsPermitted ||
                        !_mediaListenerPermitted)) ...[
                  const SizedBox(height: 10),
                  _buildPermissionsBanner(pal),
                ],

                const SizedBox(height: 14),

                if (partner == null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: pal.softBorder),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.favorite_border_rounded, size: 32, color: pal.accent),
                        const SizedBox(height: 10),
                        Text(
                          'Waiting for Partner',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: pal.primaryInk,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Live battery, screen activity, steps, and GPS radar appear only when you are paired with your partner.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: pal.mutedInk, height: 1.4),
                        ),
                      ],
                    ),
                  )
                else ...[
                  // Clean 2-tab Segmented Control: Live Pulse | History & Trails
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: pal.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: pal.softBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedTab = 0),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _selectedTab == 0 ? pal.accent : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'Live Pulse',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: _selectedTab == 0
                                      ? ThemeData.estimateBrightnessForColor(pal.accent) == Brightness.dark
                                          ? Colors.white
                                          : const Color(0xFF1A1C22)
                                      : pal.mutedInk,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedTab = 1),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _selectedTab == 1 ? pal.accent : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'History & Trails',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: _selectedTab == 1
                                      ? ThemeData.estimateBrightnessForColor(pal.accent) == Brightness.dark
                                          ? Colors.white
                                          : const Color(0xFF1A1C22)
                                      : pal.mutedInk,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (_selectedTab == 0) ...[
                    _buildHumanStatusSummary(telemetry: telemetry, pLoc: pLoc, pal: pal),
                    const SizedBox(height: 12),
                    // LIVE HARDWARE PULSE BENTO GRID
                    _sectionTitle('LIVE HARDWARE & DEVICE PULSE', pal),
                    const SizedBox(height: 8),
                    _buildTelemetrySection(
                      telemetry: telemetry,
                      movementState: movementState,
                      pLoc: pLoc,
                      pal: pal,
                    ),

                    const SizedBox(height: 16),

                    // Burn-After-Reading Secret Whispers
                    _sectionTitle('BURN-AFTER-READING WHISPERS', pal),
                    const SizedBox(height: 8),
                    _buildWhispersSection(
                      stage: stage,
                      userId: user?.id ?? '',
                      spaceId: spaceId,
                      pal: pal,
                    ),
                  ] else ...[
                    // HISTORY & TRAILS TAB
                    _sectionTitle('MOVEMENT & ACTIVITY ANALYTICS', pal),
                    const SizedBox(height: 8),
                    _buildMovementAnalyticsSection(
                      world: world,
                      stage: stage,
                      weather: weather,
                      partnerName: partnerName,
                      stayPointCount: stayPoints.length,
                      pal: pal,
                    ),
                    const SizedBox(height: 14),
                    _buildPastDaysSection(stage: stage, pal: pal),
                    const SizedBox(height: 14),
                    _sectionTitle('LOCATION & ROUTE HISTORY', pal),
                    const SizedBox(height: 8),
                    _buildOfflineAwareRouteCard(
                      pLoc: pLoc,
                      telemetry: telemetry,
                      journeyPoints: (_snappedTrail != null && _snappedTrail!.length >= 2)
                          ? _snappedTrail!
                          : journeyPoints,
                      pinnedPlaces: world.pinnedPlaces,
                      geoEvents: geoEvents,
                      stayPoints: stayPoints,
                      partnerName: partnerName,
                      isDark: useDarkMapTint,
                      pal: pal,
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildHumanStatusSummary({
    required DeviceTelemetry? telemetry,
    required dynamic pLoc,
    required DossierPalette pal,
  }) {
    final screenState = telemetry == null
        ? 'Waiting for pulse'
        : (telemetry.isDeviceUnlocked || telemetry.isScreenOn)
            ? 'Phone active'
            : 'Phone resting';
    final net = telemetry == null
        ? 'Offline'
        : telemetry.networkType == 'wifi'
            ? 'On Wi-Fi'
            : telemetry.networkType == 'mobile'
                ? 'On Mobile Data'
                : 'Offline';
    final bat = telemetry != null ? '${telemetry.batteryLevel}%' : '--';
    final updated = telemetry != null ? _formatIsoRelative(telemetry.updatedAt) : '';
    final placeName = pLoc?.placeName?.toString();
    final place = (placeName != null && placeName.isNotEmpty) ? '$placeName · ' : '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: pal.softBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, size: 16, color: pal.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$place$screenState · $net · $bat${updated.isNotEmpty ? " · $updated" : ""}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: pal.primaryInk,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text, DossierPalette pal) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
          color: pal.mutedInk,
        ),
      ),
    );
  }

  Widget _buildPartnerHeroCard({
    required dynamic partner,
    required String partnerName,
    required DeviceTelemetry? telemetry,
    required dynamic pLoc,
    required StageProvider stage,
    required WorldProvider world,
    required DossierPalette pal,
  }) {
    final lastUpdated = telemetry?.updatedAt.isNotEmpty == true
        ? _formatIsoRelative(telemetry!.updatedAt)
        : (pLoc != null ? _formatIsoRelative(pLoc.updatedAt) : 'Awaiting signal');

    final placeLabel = (pLoc?.placeName != null && pLoc!.placeName!.isNotEmpty)
        ? pLoc.placeName!
        : 'Location pending';

    final telemetryDt = telemetry != null ? DateTime.tryParse(telemetry.updatedAt) : null;
    final isOfflineNet = telemetry != null &&
        (telemetry.networkType == 'offline' || telemetry.networkType == 'none');
    final isStale5m = telemetryDt == null ||
        DateTime.now().difference(telemetryDt).inMinutes >= 5 ||
        isOfflineNet;
    final isLive2m = !isOfflineNet &&
        telemetryDt != null &&
        DateTime.now().difference(telemetryDt).inMinutes < 2;
    final isOffline10m = telemetryDt != null &&
        DateTime.now().difference(telemetryDt).inMinutes >= 10;
    final isScreenActiveNow = !isStale5m &&
        telemetry != null &&
        (telemetry.isDeviceUnlocked || telemetry.isScreenOn);
    final inAppTs = telemetry?.lastActivityAt ?? telemetry?.appSessionStartAt;
    final isInAppNow = !isStale5m &&
        telemetry != null &&
        telemetry.appInForeground &&
        inAppTs != null &&
        DateTime.now().difference(inAppTs.toLocal()).inMinutes < 3;

    final statusColor = (isInAppNow || isScreenActiveNow)
        ? pal.softGreen
        : (isOfflineNet || isOffline10m
            ? pal.mutedInk
            : (isStale5m ? pal.softAmber : pal.mutedInk));
    final statusLabel = telemetry == null
        ? 'STANDBY'
        : (isOfflineNet || isOffline10m)
            ? 'OFFLINE'
            : isStale5m
                ? 'PHONE IDLE'
                : isInAppNow
                    ? 'IN APP NOW'
                    : (isScreenActiveNow
                        ? (isLive2m ? 'PHONE ACTIVE' : 'SCREEN ON')
                        : 'SCREEN OFF');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [pal.heroStart, pal.card],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: pal.softBorder, width: 1.0),
      ),
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onLongPress: _openDebugScreen,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.55),
                      width: 1.6,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 23,
                    backgroundColor: pal.accent.withValues(alpha: 0.14),
                    backgroundImage: partner?.avatarUrl != null
                        ? CachedNetworkImageProvider(partner!.avatarUrl!)
                        : null,
                    child: partner?.avatarUrl == null
                        ? Text(
                            partnerName.isNotEmpty ? partnerName[0].toUpperCase() : 'P',
                            style: TextStyle(color: pal.primaryInk, fontWeight: FontWeight.bold, fontSize: 17),
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            partnerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: pal.primaryInk,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (stage.isTelemetryRequestPending) ...[
                                SizedBox(
                                  width: 8,
                                  height: 8,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.5,
                                    color: pal.softAmber,
                                  ),
                                ),
                                const SizedBox(width: 5),
                              ],
                              Text(
                                stage.isTelemetryRequestPending ? 'SYNCING' : statusLabel,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                  color: stage.isTelemetryRequestPending ? pal.softAmber : statusColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '📍 $placeLabel${pLoc?.accuracy != null ? ' (±${pLoc.accuracy!.toStringAsFixed(0)}m)' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: pal.mutedInk, fontWeight: FontWeight.w500),
                          ),
                        ),
                        Text(
                          ' · $lastUpdated',
                          style: TextStyle(fontSize: 11.2, color: pal.mutedInk, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    if (world.liveDistanceKm != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        world.formattedLiveDistance,
                        style: TextStyle(fontSize: 11.2, color: pal.softBlush, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: pal.subtleFill,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Share my live device telemetry',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: pal.primaryInk),
                  ),
                ),
                Switch.adaptive(
                  value: stage.isTelemetrySharingEnabled,
                  activeColor: pal.accent,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (val) {
                    HapticFeedback.selectionClick();
                    stage.setTelemetrySharingEnabled(val);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionsBanner(DossierPalette pal) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: pal.softBorder, width: 1.0),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Accuracy setup:',
            style: TextStyle(fontSize: 11, color: pal.mutedInk, fontWeight: FontWeight.w700),
          ),
          if (!_usageStatsPermitted)
            _permissionChip('Screen & Unlocks', pal.softBlue, pal, () async {
              await _showRestrictedPermissionGuide(
                title: 'Enable Screen & Unlocks',
                settingName: 'Usage access',
                pal: pal,
                onOpenTarget: DeviceStatusService.openUsageStatsSettings,
              );
              await _loadPermissionsAndSnapTrail();
            }),
          if (!_mediaListenerPermitted)
            _permissionChip('Now Listening', pal.softViolet, pal, () async {
              await _showRestrictedPermissionGuide(
                title: 'Enable Now Listening',
                settingName: 'Device & app notifications',
                pal: pal,
                onOpenTarget: DeviceStatusService.openMediaListenerSettings,
              );
              await _loadPermissionsAndSnapTrail();
            }),
          if (!_batteryOptExempt)
            _permissionChip('Battery Opt', pal.softAmber, pal, () async {
              await DeviceStatusService.requestIgnoreBatteryOptimizations();
              await _loadPermissionsAndSnapTrail();
            }),
          if (!_healthConnectPermitted)
            _permissionChip('Health Steps', pal.softGreen, pal, () async {
              await DeviceStatusService.requestHealthConnectPermissions();
              await _loadPermissionsAndSnapTrail();
            }),
        ],
      ),
    );
  }

  Future<void> _showRestrictedPermissionGuide({
    required String title,
    required String settingName,
    required DossierPalette pal,
    required Future<bool> Function() onOpenTarget,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: pal.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: pal.softBorder),
        ),
        title: Text(
          title,
          style: TextStyle(color: pal.primaryInk, fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Android blocks "$settingName" for sideloaded APKs until you unlock Restricted Settings once:\n\n'
          '1. Tap "2. Open $settingName" below and try tapping the switch once (even if greyed out — this makes Android reveal the unlock option).\n'
          '2. Come back here and tap "1. Open App Info".\n'
          '3. In App Info, tap the ⋮ menu (top-right) → "Allow restricted settings" → confirm with PIN/fingerprint.\n'
          '4. Tap "2. Open $settingName" again — the switch will now turn ON.',
          style: TextStyle(color: pal.mutedInk, fontSize: 12.5, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await DeviceStatusService.openAppDetailsSettings();
            },
            child: Text('1. Open App Info', style: TextStyle(color: pal.softAmber, fontWeight: FontWeight.w700)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: pal.softBlue),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await onOpenTarget();
            },
            child: Text('2. Open $settingName', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _permissionChip(String label, Color tint, DossierPalette pal, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: tint.withValues(alpha: 0.45), width: 1.0),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: pal.primaryInk),
        ),
      ),
    );
  }

  Widget _buildTelemetrySection({
    required DeviceTelemetry? telemetry,
    required String? movementState,
    required dynamic pLoc,
    required DossierPalette pal,
  }) {
    final lastUpdatedDt = telemetry != null ? DateTime.tryParse(telemetry.updatedAt) : null;
    final isOfflineNetwork = telemetry != null &&
        (telemetry.networkType == 'offline' || telemetry.networkType == 'none');
    final isStaleSync = lastUpdatedDt == null ||
        DateTime.now().difference(lastUpdatedDt.toLocal()).inMinutes >= 5 ||
        isOfflineNetwork;
    final isScreenActive = telemetry != null &&
        !isStaleSync &&
        (telemetry.isDeviceUnlocked || telemetry.isScreenOn);
    final screenLabel = telemetry == null
        ? 'Awaiting signal'
        : isOfflineNetwork
            ? 'Offline'
            : isStaleSync
                ? (telemetry.isDeviceUnlocked || telemetry.isScreenOn
                    ? 'Last: Screen On'
                    : 'Phone Idle')
                : (telemetry.isDeviceUnlocked
                    ? 'Unlocked'
                    : (telemetry.isScreenOn ? 'Screen On' : 'Screen Off'));

    final todayKey = TelemetryMath.localDateKeyFor(
      DateTime.now(),
      timeZoneOffsetMinutes: telemetry?.timeZoneOffsetMinutes,
    );
    final isTelemetryToday = telemetry != null &&
        TelemetryMath.isTelemetryFromToday(
          dateKey: telemetry.dateKey,
          updatedAt: DateTime.tryParse(telemetry.updatedAt),
          todayDateKey: todayKey,
          timeZoneOffsetMinutes: telemetry.timeZoneOffsetMinutes,
        );

    final screenMins = (isTelemetryToday)
        ? (telemetry.screenTimeSecondsToday / 60).round()
        : 0;
    final unlockCount = isTelemetryToday ? (telemetry.unlockCountToday ?? 0) : 0;
    final lockCount = isTelemetryToday ? (telemetry.lockCountToday ?? 0) : 0;
    final effectiveUnlocks = (lockCount > 0 && unlockCount == 0)
        ? (isScreenActive ? lockCount + 1 : lockCount)
        : unlockCount;

    final rawSessionMins = (isScreenActive && telemetry.lastUnlockedAt != null)
        ? DateTime.now().difference(telemetry.lastUnlockedAt!.toLocal()).inMinutes.clamp(0, 720)
        : 0;
    final activeSessionMins = screenMins > 0
        ? rawSessionMins.clamp(0, screenMins)
        : rawSessionMins;
    final screenTotalLabel = screenMins >= 60
        ? '${screenMins ~/ 60}h ${screenMins % 60}m'
        : '${screenMins}m';

    final todaySummarySuffix = isTelemetryToday
        ? '$screenTotalLabel today · $effectiveUnlocks unlocks'
        : 'No sync today yet';

    final unlockSub = telemetry == null
        ? 'Needs partner app active'
        : isOfflineNetwork
            ? 'No internet · Last seen ${_formatRelativeTime(lastUpdatedDt)} · $todaySummarySuffix'
            : isStaleSync
                ? 'Last synced ${_formatRelativeTime(lastUpdatedDt)} · $todaySummarySuffix'
                : (isScreenActive
                    ? '${activeSessionMins > 0 ? '${activeSessionMins}m session · ' : 'Active · '}$screenTotalLabel today · $effectiveUnlocks unlocks'
                    : (telemetry.lastLockedAt != null
                        ? 'Off ${_formatRelativeTime(telemetry.lastLockedAt)} · $screenTotalLabel today · $effectiveUnlocks unlocks'
                        : '$screenTotalLabel today · $effectiveUnlocks unlocks'));

    final netAge = TelemetryMath.formatAgeLabel(telemetry?.networkUpdatedAt);
    final netStale = TelemetryMath.isTimestampStale(telemetry?.networkUpdatedAt);
    final rawNetName = switch (telemetry?.networkType) {
      'wifi' => telemetry?.wifiSsid != null
          ? 'Wi-Fi • ${telemetry!.wifiSsid}'
          : 'Wi-Fi',
      'mobile' => 'Mobile Data',
      'online' => 'Online',
      'offline' || 'none' => 'Data / Wi-Fi Off',
      _ => 'Unknown',
    };
    final netLabel = telemetry == null
        ? 'Awaiting signal'
        : isOfflineNetwork
            ? 'Data / Wi-Fi Off'
            : netStale
                ? 'Offline / Unreachable'
                : switch (telemetry.networkType) {
                    'wifi' => telemetry.wifiSsid != null
                        ? 'Wi-Fi • ${telemetry.wifiSsid}'
                        : 'Wi-Fi Connected',
                    'mobile' => 'Mobile Data',
                    'online' => 'Online',
                    _ => 'Awaiting signal',
                  };
    final sigStr = (!netStale &&
            telemetry?.networkType == 'wifi' &&
            telemetry?.networkSignalBars != null)
        ? ' • ${telemetry!.networkSignalBars}/4 bars'
        : '';
    final netSub = telemetry == null
        ? 'Awaiting status'
        : isOfflineNetwork
            ? 'Last updated $netAge'
            : netStale
                ? 'No sync since $netAge (was $rawNetName)'
                : 'Updated $netAge$sigStr';

    final batAge = TelemetryMath.formatAgeLabel(telemetry?.batteryUpdatedAt);
    final batStale = TelemetryMath.isTimestampStale(telemetry?.batteryUpdatedAt);
    final batLabel = telemetry != null && telemetry.batteryLevel >= 0
        ? '${telemetry.batteryLevel}%${telemetry.isCharging ? ' ⚡ Charging' : ''}'
        : 'Unknown';
    final chargeSrc = switch (telemetry?.chargingSource) {
      'ac' => 'Fast/AC',
      'usb' => 'USB',
      'wireless' => 'Wireless',
      _ => 'Plugged in',
    };
    final tempStr = (telemetry?.batteryTempC != null)
        ? ' • ${telemetry!.batteryTempC!.toStringAsFixed(1)}°C'
        : '';
    final saverStr = telemetry?.isPowerSaveMode == true ? ' • Saver ON' : '';
    final batSub = telemetry == null
        ? 'Awaiting signal'
        : (batStale
            ? 'Last updated $batAge'
            : '${telemetry.isCharging ? chargeSrc : 'On battery'}$tempStr$saverStr • $batAge');

    final moveLabel = movementState ?? 'Awaiting GPS speed';
    final altStr = (pLoc?.altitudeM != null) ? ' • Alt ${pLoc!.altitudeM!.round()}m' : '';
    final gpsAccSub = pLoc?.accuracy != null
        ? () {
            final acc = pLoc!.accuracy!.round();
            final quality = acc <= 12
                ? 'Strong GPS'
                : (acc <= 25 ? 'Good GPS' : (acc <= 45 ? 'Fair Signal' : 'Weak Signal'));
            return '$quality • ±$acc meters$altStr';
          }()
        : 'Waiting for GPS fix';

    final hasInAppMusic = telemetry?.nowPlayingTitle?.isNotEmpty == true;
    final hasExtMusic = telemetry?.extNowPlayingTitle?.isNotEmpty == true;
    final musicLabel = hasInAppMusic
        ? telemetry!.nowPlayingTitle!
        : (hasExtMusic ? telemetry!.extNowPlayingTitle! : 'Silent / Idle');
    final musicSub = hasInAppMusic
        ? 'By ${telemetry!.nowPlayingArtist ?? 'Artist'} • Playing in Sanctuary'
        : (hasExtMusic
            ? '${telemetry!.extNowPlayingArtist ?? ''} • Playing on ${telemetry.extNowPlayingApp ?? 'Music App'}'
            : 'No active media detected');

    // Sound, Call & Audio Output
    final soundAge = TelemetryMath.formatAgeLabel(telemetry?.soundUpdatedAt);
    final soundLabel = telemetry == null
        ? 'Awaiting signal'
        : (telemetry.callState == 'in_call'
            ? '📞 In a Call'
            : (telemetry.callState == 'ringing'
                ? '📲 Ringing'
                : (telemetry.isDndOn
                    ? '🌙 Do Not Disturb'
                    : switch (telemetry.ringerMode) {
                        'silent' => '🔕 Silent',
                        'vibrate' => '📳 Vibrate',
                        'normal' => '🔔 Ring On',
                        _ => 'Pending Sync',
                      })));
    final audioOutStr = switch (telemetry?.audioOutput) {
      'bluetooth' => '🎧 Bluetooth Audio',
      'wired' => '🎧 Wired Earphones',
      _ => '🔊 Phone Speaker',
    };
    final soundSub = telemetry == null
        ? 'Awaiting status'
        : (telemetry.soundUpdatedAt == null
            ? 'Syncs on next update'
            : '$audioOutStr • $soundAge');

    // Stillness & Ambient Context
    final ambientLabel = telemetry == null
        ? 'Awaiting signal'
        : switch (telemetry.ambientContext) {
            'in_pocket' => '👖 In Pocket / Bag',
            'dark_room' => '🌑 Dark Room',
            'indoors' => '🏠 Indoors',
            'outdoors' => '☀️ Outdoors',
            _ => isScreenActive ? '📱 Active' : '💤 Resting',
          };
    final untouchedMins = (!isScreenActive && telemetry?.lastActivityAt != null)
        ? DateTime.now().difference(telemetry!.lastActivityAt!.toLocal()).inMinutes.clamp(0, 1440)
        : 0;
    final untouchedText = untouchedMins >= 60
        ? '${untouchedMins ~/ 60}h ${untouchedMins % 60}m'
        : '${untouchedMins}m';
    final ambientAge = TelemetryMath.formatAgeLabel(telemetry?.ambientUpdatedAt ?? telemetry?.soundUpdatedAt);
    final ambientSub = telemetry == null
        ? 'Awaiting status'
        : (isScreenActive
            ? 'In hand / active • $ambientAge'
            : (untouchedMins > 0
                ? 'Untouched for $untouchedText • $ambientAge'
                : 'Resting • $ambientAge'));

    final recentEvents = isTelemetryToday
        ? (telemetry.recentScreenEvents ?? const <ScreenEvent>[])
        : const <ScreenEvent>[];

    final ringerIcon = telemetry == null
        ? Icons.notifications_none_rounded
        : (telemetry.callState == 'in_call'
            ? Icons.call_rounded
            : (telemetry.isDndOn
                ? Icons.do_not_disturb_on_rounded
                : switch (telemetry.ringerMode) {
                    'silent' => Icons.notifications_off_rounded,
                    'vibrate' => Icons.vibration_rounded,
                    _ => Icons.notifications_active_rounded,
                  }));

    return Column(
      children: [
        // Row 1 (Equal-height Bento 2-col): Screen Activity + Pages of Us App Activity
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _metricTile(
                  icon: isScreenActive ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                  title: 'SCREEN & LOCKS',
                  value: screenLabel,
                  subtitle: unlockSub,
                  accent: isScreenActive ? pal.softGreen : pal.mutedInk,
                  pal: pal,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final world = context.read<WorldProvider>();
                    final stage = context.read<StageProvider>();
                    final resolved = world.resolvePartnerMetrics(
                      telemetry: telemetry,
                      savedSummaries: stage.partnerDailySummaries,
                    );
                    final telSec = isTelemetryToday ? (telemetry.appTimeSecondsToday ?? 0) : 0;
                    final summarySec = resolved.appMinutesToday * 60;
                    final appSec = telSec > summarySec ? telSec : summarySec;
                    final appMins = appSec ~/ 60;
                    final appTodayStr = appMins >= 60
                        ? '${appMins ~/ 60}h ${appMins % 60}m'
                        : (appMins > 0
                            ? '${appMins}m'
                            : (appSec > 0 ? '${appSec}s' : '0m'));
                    final lastInAppAt = telemetry?.lastActivityAt ?? telemetry?.appSessionStartAt;
                    final isInAppNow = isTelemetryToday &&
                        (telemetry.appInForeground == true) &&
                        lastInAppAt != null &&
                        DateTime.now().difference(lastInAppAt.toLocal()).inMinutes < 3;
                    final appVal = telemetry == null
                        ? 'Awaiting signal'
                        : (isInAppNow
                            ? 'In App Now'
                            : (appSec > 0 ? 'Used Today' : 'Not Opened'));
                    final appSub = telemetry == null
                        ? 'Awaiting status'
                        : (isInAppNow
                            ? 'Active now · $appTodayStr in app today'
                            : (lastInAppAt != null
                                ? 'Last in app ${_formatRelativeTime(lastInAppAt)} · $appTodayStr today'
                                : (appSec > 0
                                    ? '$appTodayStr in app today'
                                    : 'No app session today')));
                    return _metricTile(
                      icon: isInAppNow ? Icons.visibility_rounded : Icons.phone_android_rounded,
                      title: 'APP ACTIVITY',
                      value: appVal,
                      subtitle: appSub,
                      accent: isInAppNow
                          ? pal.softGreen
                          : (appSec > 0 ? pal.softBlue : pal.mutedInk),
                      pal: pal,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Row 2 (Equal-height Bento 2-col): Network + Battery
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _metricTile(
                  icon: telemetry?.networkType == 'wifi'
                      ? Icons.wifi_rounded
                      : (telemetry?.networkType == 'offline'
                          ? Icons.wifi_off_rounded
                          : Icons.signal_cellular_alt_rounded),
                  title: 'NETWORK',
                  value: netLabel,
                  subtitle: netSub,
                  accent: (isOfflineNetwork || netStale) ? pal.softAmber : pal.softBlue,
                  pal: pal,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metricTile(
                  icon: telemetry?.isCharging == true
                      ? Icons.battery_charging_full_rounded
                      : Icons.battery_std_rounded,
                  title: 'BATTERY',
                  value: batLabel,
                  subtitle: batSub,
                  accent: batStale
                      ? pal.softAmber
                      : (telemetry?.isCharging == true ? pal.softGreen : pal.softBlue),
                  pal: pal,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Row 3 (Equal-height Bento 2-col): Alert / Ringer Mode + Movement & GPS
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _metricTile(
                  icon: ringerIcon,
                  title: 'ALERT MODE',
                  value: soundLabel,
                  subtitle: soundSub,
                  accent: (telemetry?.isDndOn == true || telemetry?.ringerMode == 'silent')
                      ? pal.softAmber
                      : pal.softViolet,
                  pal: pal,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metricTile(
                  icon: Icons.directions_run_rounded,
                  title: 'MOVEMENT & GPS',
                  value: moveLabel,
                  subtitle: gpsAccSub,
                  accent: pal.accent,
                  pal: pal,
                ),
              ),
            ],
          ),
        ),
        if (telemetry?.ambientUpdatedAt != null && !ambientLabel.toLowerCase().contains('resting')) ...[
          const SizedBox(height: 10),
          _metricTile(
            icon: Icons.wb_twilight_rounded,
            title: 'AMBIENT CONTEXT',
            value: ambientLabel,
            subtitle: ambientSub,
            accent: pal.softAmber,
            pal: pal,
            fullWidth: true,
          ),
        ],
        const SizedBox(height: 10),
        // Row 4: Now Listening (Spotify, YouTube Music, etc.)
        _metricTile(
          icon: Icons.headphones_rounded,
          title: 'NOW LISTENING',
          value: musicLabel,
          subtitle: musicSub,
          accent: hasExtMusic ? pal.softGreen : pal.softViolet,
          pal: pal,
          fullWidth: true,
        ),
        if (telemetry != null && (telemetry.foregroundApp != null || telemetry.topAppsToday.isNotEmpty)) ...[
          const SizedBox(height: 10),
          _metricTile(
            icon: Icons.apps_rounded,
            title: 'APP ACTIVITY TODAY',
            value: telemetry.foregroundApp ?? 'Recent Apps',
            subtitle: telemetry.topAppsToday
                .map((a) => '${a['app']}: ${a['minutes']}m')
                .join(' • '),
            accent: pal.softBlue,
            pal: pal,
            fullWidth: true,
          ),
        ],
        if (recentEvents.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: pal.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: pal.softBorder, width: 1.0),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () => setState(() => _showUnlockLog = !_showUnlockLog),
                  borderRadius: BorderRadius.circular(8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'RECENT SCREEN ACTIVITY (${recentEvents.length})',
                        style: TextStyle(
                          fontSize: 10.5,
                          letterSpacing: 0.7,
                          fontWeight: FontWeight.w700,
                          color: pal.mutedInk,
                        ),
                      ),
                      Icon(
                        _showUnlockLog ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                        size: 18,
                        color: pal.mutedInk,
                      ),
                    ],
                  ),
                ),
                if (_showUnlockLog) ...[
                  const SizedBox(height: 8),
                  ...recentEvents.reversed.take(6).map((ev) {
                    final dt = DateTime.fromMillisecondsSinceEpoch(ev.timestampMs);
                    final timeStr = _formatExactAndRelative(dt);
                    final durStr = ev.durationSeconds > 0
                        ? ' (${ev.durationSeconds}s)'
                        : '';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '${ev.type == 'unlock' ? '🔓 Screen On • Unlocked' : '🔒 Screen Off • Locked'} at $timeStr$durStr',
                        style: TextStyle(fontSize: 11.5, color: pal.primaryInk),
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPastDaysSection({
    required StageProvider stage,
    required DossierPalette pal,
  }) {
    final pastSummaries = stage.partnerDailySummaries;
    if (pastSummaries.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: pal.softBorder, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PAST DAYS ACTIVITY (${pastSummaries.length})',
            style: TextStyle(
              fontSize: 10.5,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w800,
              color: pal.mutedInk,
            ),
          ),
          const SizedBox(height: 10),
          ...pastSummaries.take(10).map((day) {
            final parsedDay = DateTime.tryParse(day.dateKey);
            final dateLabel = parsedDay != null
                ? DateFormat('EEE, MMM d').format(parsedDay)
                : day.dateKey;
            final appM = day.appTimeSeconds ~/ 60;
            final appStr = appM >= 60 ? '${appM ~/ 60}h ${appM % 60}m' : '${appM}m';
            final scrM = day.screenTimeSeconds ~/ 60;
            final scrStr = scrM >= 60 ? '${scrM ~/ 60}h ${scrM % 60}m' : '${scrM}m';
            return Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: pal.subtleFill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Text(
                    dateLabel,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: pal.primaryInk),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Screen $scrStr · ${day.unlockCount} unlocks · App $appStr',
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: pal.mutedInk),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildOfflineAwareRouteCard({
    required dynamic pLoc,
    required DeviceTelemetry? telemetry,
    required List<JourneyPoint> journeyPoints,
    required List<dynamic> pinnedPlaces,
    required List<dynamic> geoEvents,
    required List<dynamic> stayPoints,
    required String partnerName,
    required bool isDark,
    required DossierPalette pal,
  }) {
    final trailCoords = journeyPoints
        .where((p) => p.lat != 0.0 && p.lng != 0.0)
        .map((p) => LatLng(p.lat, p.lng))
        .toList();
    final hasPartnerCoord = pLoc != null && (pLoc.lat != 0.0 || pLoc.lng != 0.0);
    final lastDt = telemetry != null ? DateTime.tryParse(telemetry.updatedAt) : null;
    final isOffline = lastDt == null || DateTime.now().difference(lastDt).inMinutes >= 10;

    if (isOffline || trailCoords.length < 2) {
      final place = (pLoc?.placeName != null && pLoc!.placeName!.isNotEmpty)
          ? pLoc.placeName!
          : 'Location pending';
      final coordsStr = hasPartnerCoord
          ? '${pLoc.lat.toStringAsFixed(4)}, ${pLoc.lng.toStringAsFixed(4)}'
          : 'Coordinates awaiting GPS';
      final accStr = pLoc?.accuracy != null ? '±${pLoc.accuracy!.toStringAsFixed(0)}m' : 'N/A';
      final syncedStr = pLoc != null ? _formatIsoRelative(pLoc.updatedAt) : 'Unknown';

      return Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: pal.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: pal.softBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.location_history_rounded, color: pal.accent, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Last Confirmed Location',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: pal.primaryInk),
                      ),
                    ),
                    if (hasPartnerCoord)
                      TextButton.icon(
                        onPressed: () => setState(() => _showOfflineMap = !_showOfflineMap),
                        icon: Icon(
                          _showOfflineMap ? Icons.map_rounded : Icons.map_outlined,
                          size: 16,
                          color: pal.accent,
                        ),
                        label: Text(
                          _showOfflineMap ? 'Hide Map' : 'View on Map',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: pal.accent),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  place,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: pal.primaryInk),
                ),
                const SizedBox(height: 4),
                Text(
                  'Coords: $coordsStr · Accuracy: $accStr · Synced $syncedStr',
                  style: TextStyle(fontSize: 11.5, color: pal.mutedInk),
                ),
              ],
            ),
          ),
          if (_showOfflineMap && hasPartnerCoord) ...[
            const SizedBox(height: 10),
            _buildBreadcrumbTrailMap(
              pLoc: pLoc,
              telemetry: telemetry,
              journeyPoints: journeyPoints,
              pinnedPlaces: pinnedPlaces,
              partnerName: partnerName,
              isDark: isDark,
              pal: pal,
            ),
          ],
          if (geoEvents.isNotEmpty || stayPoints.isNotEmpty) ...[
            const SizedBox(height: 10),
            _buildTimelineLog(geoEvents: geoEvents, stayPoints: stayPoints, pal: pal),
          ],
        ],
      );
    }

    return Column(
      children: [
        _buildBreadcrumbTrailMap(
          pLoc: pLoc,
          telemetry: telemetry,
          journeyPoints: journeyPoints,
          pinnedPlaces: pinnedPlaces,
          partnerName: partnerName,
          isDark: isDark,
          pal: pal,
        ),
        const SizedBox(height: 10),
        _buildTimelineLog(geoEvents: geoEvents, stayPoints: stayPoints, pal: pal),
      ],
    );
  }

  Widget _buildMovementAnalyticsSection({
    required WorldProvider world,
    required StageProvider stage,
    required dynamic weather,
    required String partnerName,
    required int stayPointCount,
    required DossierPalette pal,
  }) {
    final metrics = world.resolvePartnerMetrics(
      telemetry: stage.partnerTelemetry,
      savedSummaries: stage.partnerDailySummaries,
    );
    final todayKm = metrics.distanceKmToday;
    final weekKm = metrics.weekTrailKm;
    final monthKm = metrics.monthTrailKm;
    final stepsText = metrics.stepsToday != null ? '${metrics.stepsToday}' : 'Unknown';
    final walkMins = metrics.walkingMinutesToday;
    final appMins = metrics.appMinutesToday;
    final origin = world.effectivePartnerDeparturePlace;
    final mood = stage.partnerMood;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: pal.softBorder, width: 1.0),
      ),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _statBox('TODAY DISTANCE', '${todayKm.toStringAsFixed(2)} km', pal.accent, pal),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _statBox('STEPS TODAY', stepsText, pal.softGreen, pal),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _statBox('WALKING TIME', '$walkMins min', pal.softAmber, pal),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _statBox('APP TIME TODAY', '${appMins}m', pal.softBlush, pal),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _statBox('7-DAY TRAIL', '${weekKm.toStringAsFixed(1)} km', pal.softBlue, pal),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _statBox('30-DAY TRAIL', '${monthKm.toStringAsFixed(1)} km', pal.softViolet, pal),
                ),
              ],
            ),
          ),
          if (metrics.discrepancy != null && metrics.discrepancy!.hasDiscrepancy) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: pal.subtleFill,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: pal.softBorder, width: 1.0),
              ),
              child: Text(
                metrics.discrepancy!.note,
                style: TextStyle(fontSize: 11, color: pal.mutedInk),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Divider(color: pal.softBorder, height: 1),
          const SizedBox(height: 10),
          _detailRow(Icons.flag_outlined, 'Started Today At', origin, pal),
          const SizedBox(height: 6),
          _detailRow(
            Icons.place_outlined,
            'Zone Stops Today',
            '$stayPointCount ${stayPointCount == 1 ? 'stop' : 'stops'} recorded',
            pal,
          ),
          if (world.partnerStayPointsToday.isNotEmpty) ...[
            const SizedBox(height: 6),
            () {
              final currentStay = world.partnerStayPointsToday.lastWhere(
                (s) => s.isCurrent,
                orElse: () => world.partnerStayPointsToday.last,
              );
              final stayMins = DateTime.now().difference(currentStay.arrivalTime).inMinutes.clamp(0, 1440);
              final stayText = stayMins >= 60
                  ? '${stayMins ~/ 60}h ${stayMins % 60}m'
                  : '${stayMins}m';
              return _detailRow(
                Icons.timelapse_rounded,
                'Current Stay Duration',
                '${currentStay.placeName} • Since ${DateFormat('h:mm a').format(currentStay.arrivalTime.toLocal())} ($stayText)',
                pal,
              );
            }(),
          ],
          if (metrics.stepsToday != null && metrics.stepsToday! > 0) ...[
            const SizedBox(height: 6),
            _detailRow(
              Icons.local_fire_department_outlined,
              'Health App Steps',
              '${metrics.stepsToday} steps • ~${(metrics.stepsToday! * 0.04).round()} kcal • ~${(metrics.stepsToday! * 0.00075).toStringAsFixed(2)} km stride',
              pal,
            ),
          ],
        ],
      ),
    );
  }

  Widget _statBox(String label, String value, Color accent, DossierPalette pal) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: pal.subtleFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: pal.mutedInk,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value, DossierPalette pal) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: pal.mutedInk),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: TextStyle(fontSize: 11.5, height: 1.35, color: pal.primaryInk),
              children: [
                TextSpan(
                  text: '$label: ',
                  style: TextStyle(color: pal.mutedInk, fontWeight: FontWeight.w600),
                ),
                TextSpan(text: value),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _metricTile({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    required Color accent,
    required DossierPalette pal,
    bool fullWidth = false,
  }) {
    if (!fullWidth) {
      return Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: pal.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: pal.softBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 13.5, color: accent),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 8.8,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.45,
                      color: pal.mutedInk,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: pal.primaryInk,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              softWrap: true,
              style: TextStyle(fontSize: 11, height: 1.32, color: pal.mutedInk),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: pal.softBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 9.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: pal.mutedInk,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w800,
                    color: pal.primaryInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  softWrap: true,
                  style: TextStyle(fontSize: 11, height: 1.32, color: pal.mutedInk),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreadcrumbTrailMap({
    required dynamic pLoc,
    DeviceTelemetry? telemetry,
    required List<JourneyPoint> journeyPoints,
    required List<dynamic> pinnedPlaces,
    required String partnerName,
    required bool isDark,
    required DossierPalette pal,
  }) {
    final trailCoords = journeyPoints
        .where((p) => p.lat != 0.0 && p.lng != 0.0)
        .map((p) => LatLng(p.lat, p.lng))
        .toList();

    final hasPartnerCoord = pLoc != null && (pLoc.lat != 0.0 || pLoc.lng != 0.0);
    if (!hasPartnerCoord && trailCoords.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: pal.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: pal.softBorder),
        ),
        child: Text(
          'Awaiting partner live GPS coordinates to render today’s route trail & map.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: pal.mutedInk),
        ),
      );
    }

    final center = hasPartnerCoord ? LatLng(pLoc.lat, pLoc.lng) : trailCoords.last;
    if (_lastCenteredCoord == null ||
        (_lastCenteredCoord!.latitude - center.latitude).abs() > 0.0005 ||
        (_lastCenteredCoord!.longitude - center.longitude).abs() > 0.0005) {
      _lastCenteredCoord = center;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          try {
            _mapController.move(center, 15.0);
          } catch (_) {}
        }
      });
    }

    final usingOsm = !_isSatelliteMap && _useOsmFallback;
    final tileUrl = _isSatelliteMap
        ? 'https://mt{s}.google.com/vt/lyrs=y&x={x}&y={y}&z={z}'
        : (usingOsm
            ? 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'
            : 'https://mt{s}.google.com/vt/lyrs=m&x={x}&y={y}&z={z}');
    final subdomains = usingOsm
        ? const <String>[]
        : const ['0', '1', '2', '3'];
    final maxNativeZoom = usingOsm ? 19 : 20;

    return Container(
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: pal.softBorder),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 260,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              child: Stack(
                children: [
                  RepaintBoundary(
                    child: FlutterMap(
                      mapController: _mapController,
                    options: MapOptions(
                      initialCenter: center,
                      initialZoom: 15.0,
                      minZoom: 3.0,
                      maxZoom: 21.0,
                      onMapReady: () {
                        if (mounted) {
                          try {
                            _mapController.move(center, 15.0);
                          } catch (_) {}
                        }
                      },
                      interactionOptions: const InteractionOptions(flags: InteractiveFlag.all),
                    ),
                    children: [
                      TileLayer(
                        key: ValueKey('dossier_map_${_isSatelliteMap ? 'sat' : (usingOsm ? 'osm' : 'g')}_${isDark ? 'dark' : 'light'}'),
                        urlTemplate: tileUrl,
                        subdomains: subdomains,
                        userAgentPackageName: 'com.pagesofus.app',
                        maxZoom: 21,
                        maxNativeZoom: maxNativeZoom,
                        errorTileCallback: (tile, error, stackTrace) {
                          if (!mounted) return;
                          _tileErrorCount++;
                          if (!_isSatelliteMap && !_useOsmFallback && _tileErrorCount >= 4) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) {
                                setState(() {
                                  _useOsmFallback = true;
                                  _tileErrorCount = 0;
                                  _mapTilesLoading = true;
                                  _mapLoadFailed = false;
                                });
                              }
                            });
                          } else if (_tileErrorCount >= 8) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) {
                                setState(() {
                                  _mapTilesLoading = false;
                                  _mapLoadFailed = true;
                                });
                              }
                            });
                          }
                        },
                        tileBuilder: (context, tileWidget, tile) {
                          if (_mapTilesLoading || _mapLoadFailed) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted && (_mapTilesLoading || _mapLoadFailed)) {
                                setState(() {
                                  _mapTilesLoading = false;
                                  _mapLoadFailed = false;
                                  _tileErrorCount = 0;
                                });
                              }
                            });
                          }
                          return tileWidget;
                        },
                      ),
                      if (trailCoords.length >= 2)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: trailCoords,
                              color: const Color(0xFF3B82F6),
                              strokeWidth: 4.0,
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          ...pinnedPlaces.map(
                            (zp) => Marker(
                              point: LatLng(zp.lat, zp.lng),
                              width: 30,
                              height: 30,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: pal.card.withValues(alpha: 0.92),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: pal.softAmber, width: 1.5),
                                ),
                                alignment: Alignment.center,
                                child: Text(zp.icon, style: const TextStyle(fontSize: 13)),
                              ),
                            ),
                          ),
                          if (hasPartnerCoord)
                            Marker(
                              point: LatLng(pLoc.lat, pLoc.lng),
                              width: 38,
                              height: 38,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: pal.accent,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2.0),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  partnerName.isNotEmpty ? partnerName[0].toUpperCase() : 'P',
                                  style: const TextStyle(
                                      color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  ),
                  if (_mapTilesLoading && !_mapLoadFailed)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F161B).withValues(alpha: 0.84),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: pal.accent.withValues(alpha: 0.35)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 11,
                              height: 11,
                              child: CircularProgressIndicator(strokeWidth: 1.8, color: pal.accent),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Loading map tiles…',
                              style: TextStyle(fontSize: 10.5, color: Color(0xFFF2E4E9), fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_mapLoadFailed)
                    Positioned.fill(
                      child: Container(
                        color: pal.card.withValues(alpha: 0.92),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.map_outlined, color: pal.accent, size: 28),
                            const SizedBox(height: 8),
                            Text(
                              'Map tiles could not load. Check internet connection and retry.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: pal.primaryInk, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton.icon(
                              onPressed: () {
                                HapticFeedback.lightImpact();
                                setState(() {
                                  _tileErrorCount = 0;
                                  _mapLoadFailed = false;
                                  _mapTilesLoading = true;
                                  _useOsmFallback = !_useOsmFallback;
                                });
                              },
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: const Text('Retry Map'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: pal.accent,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  // Top-right Map Style & Center Controls
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Column(
                      children: [
                        _mapControlChip(
                          icon: _isSatelliteMap ? Icons.map_rounded : Icons.satellite_alt_rounded,
                          label: _isSatelliteMap ? 'Street' : 'Satellite',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _isSatelliteMap = !_isSatelliteMap;
                              _tileErrorCount = 0;
                              _mapLoadFailed = false;
                              _mapTilesLoading = true;
                            });
                          },
                        ),
                        const SizedBox(height: 6),
                        _mapControlChip(
                          icon: Icons.my_location_rounded,
                          label: 'Center',
                          onTap: () {
                            HapticFeedback.lightImpact();
                            _mapController.move(center, 15.5);
                          },
                        ),
                      ],
                    ),
                  ),
                  // Bottom-left Trail Counter Pill
                  Positioned(
                    bottom: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1F161B).withValues(alpha: 0.84),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: pal.accent.withValues(alpha: 0.35)),
                      ),
                      child: Text(
                        '${trailCoords.length} GPS points today • ${pinnedPlaces.length} zones',
                        style: const TextStyle(
                            fontSize: 10.5, color: Color(0xFFF2E4E9), fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Map Explanation & Exact Coordinates Bar
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              pLoc?.placeName?.isNotEmpty == true ? '📍 ${pLoc!.placeName}' : '📍 Live Coordinates',
                              style: TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.bold, color: pal.primaryInk),
                            ),
                          ),
                          Builder(
                            builder: (_) {
                              final locOn = telemetry?.isLocationEnabled;
                              final isOff = locOn == false;
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (isOff ? pal.accent : pal.softGreen).withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  locOn == null
                                      ? 'GPS Unknown'
                                      : (isOff ? 'Location OFF' : 'Location ON'),
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: isOff ? pal.accent : pal.softGreen,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Builder(
                        builder: (_) {
                          final locDt = pLoc?.updatedAt != null && pLoc!.updatedAt.isNotEmpty
                              ? DateTime.tryParse(pLoc.updatedAt)?.toLocal()
                              : null;
                          final locTimeStr = locDt != null
                              ? 'Updated ${DateFormat('MMM d, h:mm a').format(locDt)} (${_formatRelativeTime(locDt)})'
                              : 'Awaiting GPS update';
                          return Text(
                            'Lat ${center.latitude.toStringAsFixed(5)}, Lng ${center.longitude.toStringAsFixed(5)}${pLoc?.accuracy != null ? ' (±${pLoc!.accuracy!.toStringAsFixed(0)}m)' : ''} • $locTimeStr',
                            style: TextStyle(fontSize: 10.5, color: pal.mutedInk),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _openInGoogleMaps(
                    center.latitude,
                    center.longitude,
                    pLoc?.placeName ?? partnerName,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: pal.accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: pal.accent.withValues(alpha: 0.38)),
                    ),
                    child: Text(
                      'Maps ↗',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: pal.primaryInk),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mapControlChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF1F161B).withValues(alpha: 0.84),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: const Color(0xFFF2E4E9)),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFFF2E4E9)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimelineLog({
    required List<dynamic> geoEvents,
    required List<dynamic> stayPoints,
    required DossierPalette pal,
  }) {
    if (geoEvents.isEmpty && stayPoints.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: pal.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: pal.softBorder),
        ),
        child: Text(
          'No zone arrivals/departures or stops recorded yet today. Save key places on the World Map to trigger live arrival & departure alerts.',
          style: TextStyle(fontSize: 12, height: 1.4, color: pal.mutedInk),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: pal.softBorder),
      ),
      child: Column(
        children: [
          ...geoEvents.take(10).map((ev) {
            final isArrival = ev.eventType == 'arrived';
            final badgeColor = isArrival ? pal.softGreen : pal.accent;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(ev.placeIcon, style: const TextStyle(fontSize: 13)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${isArrival ? 'Arrived at' : 'Left'} ${ev.placeName}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: pal.primaryInk,
                          ),
                        ),
                        Text(
                          _formatIsoTime(ev.timestamp),
                          style: TextStyle(fontSize: 10.5, color: pal.mutedInk),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isArrival ? 'ENTERED' : 'EXITED',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: badgeColor,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          ...stayPoints.reversed.take(6).map((sp) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Text(sp.icon, style: const TextStyle(fontSize: 15)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sp.placeName,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: pal.primaryInk,
                          ),
                        ),
                        Text(
                          '${sp.timeRangeText} • ${sp.durationText}',
                          style: TextStyle(fontSize: 10.5, color: pal.mutedInk),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildWhispersSection({
    required StageProvider stage,
    required String userId,
    required String spaceId,
    required DossierPalette pal,
  }) {
    final whispers = stage.secretWhispers;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: pal.softBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _whisperCtrl,
                  style: TextStyle(fontSize: 13, color: pal.primaryInk),
                  decoration: InputDecoration(
                    hintText: 'Send a secret whisper (burns after reading)...',
                    hintStyle: TextStyle(fontSize: 12, color: pal.mutedInk),
                    filled: true,
                    fillColor: pal.subtleFill,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _sendingWhisper ? null : _sendWhisper,
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: pal.accent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _sendingWhisper
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.local_fire_department_rounded, size: 18, color: Colors.white),
                ),
              ),
            ],
          ),
          if (whispers.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...(_showAllWhispers ? whispers : whispers.take(2)).map((w) {
              final isMine = w.senderId == userId;
              return GestureDetector(
                onTap: () {
                  if (!isMine && !w.isBurned) {
                    _openAndBurnWhisper(w, spaceId, userId, pal);
                  }
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: w.isBurned
                        ? pal.subtleFill
                        : pal.accent.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: w.isBurned ? pal.softBorder : pal.accent.withValues(alpha: 0.32),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        w.isBurned
                            ? Icons.whatshot_outlined
                            : (isMine ? Icons.lock_clock_rounded : Icons.visibility_rounded),
                        size: 17,
                        color: w.isBurned ? pal.mutedInk : pal.accent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              w.isBurned
                                  ? 'Whisper from ${w.senderNickname} • Burned & sealed 🔥'
                                  : (isMine
                                      ? 'Your sealed whisper • Waiting to be read'
                                      : 'Sealed whisper from ${w.senderNickname} • Tap to read once'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: w.isBurned ? FontWeight.normal : FontWeight.w600,
                                color: w.isBurned ? pal.mutedInk : pal.primaryInk,
                              ),
                            ),
                            if (w.createdAt.isNotEmpty)
                              Builder(
                                builder: (_) {
                                  final dt = DateTime.tryParse(w.createdAt)?.toLocal();
                                  if (dt == null) return const SizedBox.shrink();
                                  return Text(
                                    DateFormat('MMM d, h:mm a').format(dt),
                                    style: TextStyle(fontSize: 10, color: pal.mutedInk),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                      Text(
                        _formatIsoTime(w.createdAt),
                        style: TextStyle(fontSize: 10, color: pal.mutedInk),
                      ),
                    ],
                  ),
                ),
              );
            }),
            if (whispers.length > 2)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () =>
                      setState(() => _showAllWhispers = !_showAllWhispers),
                  icon: Icon(
                    _showAllWhispers
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: pal.accent,
                  ),
                  label: Text(
                    _showAllWhispers
                        ? 'Show less'
                        : 'Show all (${whispers.length})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: pal.accent,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
