import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'services/scan_store.dart';
import 'services/dashboard_sync_service.dart';
import 'services/vision_scanner_service.dart';
import 'theme/ms_theme.dart';

void main() => runApp(const MultiScanApp());

const _wordmarkAsset = 'assets/multiscan_barcode_wordmark.png';

enum CellStatus { accepted, retake, review }

class DemoCell {
  const DemoCell(this.position, this.status, this.imei, this.reason, {this.source = 'none', this.confidence = 0, this.boxes = const []});
  final String position;
  final CellStatus status;
  final String? imei;
  final String reason;
  final String source;
  final double confidence;
  final List<VisionBox> boxes;
}

List<DemoCell> buildDemoCells() => List.generate(15, (index) {
      final row = index ~/ 3 + 1;
      final column = index % 3 + 1;
      final position = 'R${row}C$column';
      if (index == 7) return DemoCell(position, CellStatus.retake, null, 'No readable IMEI');
      if (index == 12) return DemoCell(position, CellStatus.review, null, 'Demo review required');
      return DemoCell(position, CellStatus.accepted, '490154203237518', 'Demo result');
    });

class MultiScanApp extends StatelessWidget {
  const MultiScanApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(title: 'MultiScan', debugShowCheckedModeBanner: false, theme: MS.theme(), home: const _SplashGate());
}

class _SplashGate extends StatefulWidget {
  const _SplashGate();
  @override
  State<_SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<_SplashGate> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(milliseconds: 650), () {
      if (mounted) Navigator.of(context).pushReplacement(PageRouteBuilder(transitionDuration: const Duration(milliseconds: 420), pageBuilder: (_, __, ___) => const AppShell(), transitionsBuilder: (_, animation, __, child) => FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic), child: child)));
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: MS.ink,
        body: Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Image.asset(
              _wordmarkAsset,
              width: 140,
              height: 89,
              fit: BoxFit.contain,
              color: MS.surface,
              colorBlendMode: BlendMode.srcIn,
              semanticLabel: 'MultiScan',
            ),
            const SizedBox(height: 20),
            const Text('IMEI capture', style: TextStyle(color: Color(0xffa1a1a8), fontSize: 14)),
          ]),
        ),
      );
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool dashboardLinked = false;
  bool connectingDashboard = false;
  int currentSessionDevices = 0;
  int totalDevicesScanned = 0;
  int activeTrayNumber = 3;
  List<DemoCell> cells = buildDemoCells();
  List<StoredScanSummary> recentScans = const [];

  @override
  void initState() {
    super.initState();
    _restoreLatestScan();
  }

  Future<void> _restoreLatestScan() async {
    try {
      final stored = await ScanStore.instance.loadLatest();
      final recent = await ScanStore.instance.loadRecent();
      final total = await ScanStore.instance.loadTotalAccepted();
      if (mounted) setState(() { recentScans = recent; totalDevicesScanned = total; });
      if (!mounted || stored == null || stored.cells.isEmpty) return;
      setState(() {
        activeTrayNumber = stored.trayNumber;
        cells = stored.cells.map(_toDemoCell).toList();
        currentSessionDevices = cells.where((cell) => cell.status == CellStatus.accepted).length;
      });
    } catch (_) {
      // A missing or newly upgraded local database must not block the UI.
    }
  }

  void openCapture({bool replaceCurrent = false, bool nextTray = false}) {
    final scanTrayNumber = activeTrayNumber + (nextTray ? 1 : 0);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => CapturePage(onProcessed: (result) => openReview(result, trayNumber: scanTrayNumber, replaceCurrent: replaceCurrent))));
  }
  void openReview(VisionScanResult result, {required int trayNumber, required bool replaceCurrent}) {
    final scannedCells = result.cells.map(_toDemoCell).toList();
    final scanId = DateTime.now().microsecondsSinceEpoch.toString();
    unawaited(ScanStore.instance.saveScan(scanId: scanId, trayNumber: trayNumber, result: result));
    unawaited(_refreshRecentScans());
    final acceptedCount = scannedCells.where((cell) => cell.status == CellStatus.accepted).length;
    setState(() { cells = scannedCells; activeTrayNumber = trayNumber; currentSessionDevices += acceptedCount; totalDevicesScanned += acceptedCount; });
    HapticFeedback.heavyImpact();
    final unresolvedCount = scannedCells.length - acceptedCount;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Row(children: [
          Icon(unresolvedCount == 0 ? Icons.verified_rounded : Icons.fact_check_outlined, color: unresolvedCount == 0 ? const Color(0xff7fd8a6) : const Color(0xffffc46b), size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(unresolvedCount == 0 ? '$acceptedCount devices verified.' : '$acceptedCount verified · $unresolvedCount need review.')),
        ]),
        duration: const Duration(seconds: 3),
      ));
    });
    if (dashboardLinked) unawaited(_syncToDashboard(result: result, batchId: scanId, trayNumber: trayNumber));
    final navigator = Navigator.of(context);
    if (replaceCurrent) navigator.pop();
    navigator.push(MaterialPageRoute(builder: (_) => ReviewPage(imagePath: result.imagePath, trayNumber: trayNumber, cells: cells, rawBarcodeCount: result.rawBarcodeCount, uniqueBarcodeCount: result.uniqueBarcodeCount, onCellsChanged: (value) => setState(() => cells = value), onRescan: () => openCapture(replaceCurrent: true), onNextTray: () => openCapture(nextTray: true))));
  }

  DemoCell _toDemoCell(VisionCellResult cell) => DemoCell(cell.position, switch (cell.status) {
        VisionCellStatus.accepted => CellStatus.accepted,
        VisionCellStatus.review => CellStatus.review,
        VisionCellStatus.retake => CellStatus.retake,
      }, cell.imei, cell.reason, source: cell.source, confidence: cell.confidence, boxes: cell.boxes);

  Future<void> _refreshRecentScans() async {
    final recent = await ScanStore.instance.loadRecent();
    if (mounted) setState(() => recentScans = recent);
  }
  Future<void> _syncToDashboard({required VisionScanResult result, required String batchId, required int trayNumber}) async {
    try {
      await DashboardSyncService.instance.syncScan(batchId: batchId, trayNumber: trayNumber, result: result);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Scan synced to laptop dashboard.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Scan saved locally. Dashboard sync failed: $error')));
    }
  }

  Future<void> connectDashboard() async {
    if (connectingDashboard) return;
    final sessionCode = await showDialog<String>(context: context, builder: (_) => const _DashboardConnectDialog());
    if (sessionCode == null || !mounted) return;
    setState(() => connectingDashboard = true);
    try {
      await DashboardSyncService.instance.connect(sessionCode: sessionCode);
      if (mounted) setState(() => dashboardLinked = true);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not connect to laptop dashboard: $error')));
    } finally {
      if (mounted) setState(() => connectingDashboard = false);
    }
  }
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(value: SystemUiOverlayStyle.dark, child: Scaffold(body: SafeArea(bottom: false, child: HomePage(dashboardLinked: dashboardLinked, connectingDashboard: connectingDashboard, currentSessionDevices: currentSessionDevices, totalDevicesScanned: totalDevicesScanned, recentScans: recentScans, onConnectDashboard: connectDashboard, onScan: openCapture))));
}

class _DashboardConnectDialog extends StatefulWidget {
  const _DashboardConnectDialog();

  @override
  State<_DashboardConnectDialog> createState() => _DashboardConnectDialogState();
}

class _DashboardConnectDialogState extends State<_DashboardConnectDialog> {
  final codeController = TextEditingController();

  @override
  void dispose() {
    codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Connect laptop dashboard'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Enter the code shown on the laptop dashboard.'),
          const SizedBox(height: 16),
          TextField(
            controller: codeController,
            autofocus: true,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            style: const TextStyle(fontFamily: MS.mono, fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 6, color: MS.ink),
            decoration: const InputDecoration(hintText: 'ABC123'),
          ),
        ]),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(context).pop(codeController.text), child: const Text('Connect')),
        ],
      );
}

class HomePage extends StatelessWidget {
  const HomePage({required this.dashboardLinked, required this.connectingDashboard, required this.currentSessionDevices, required this.totalDevicesScanned, required this.recentScans, required this.onConnectDashboard, required this.onScan, super.key});
  final bool dashboardLinked;
  final bool connectingDashboard;
  final int currentSessionDevices;
  final int totalDevicesScanned;
  final List<StoredScanSummary> recentScans;
  final VoidCallback onConnectDashboard;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Row(children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Image.asset(
                      _wordmarkAsset,
                      width: 50,
                      height: 32,
                      fit: BoxFit.contain,
                      semanticLabel: 'MultiScan',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _ConnectionPill(linked: dashboardLinked, connecting: connectingDashboard, onTap: onConnectDashboard),
              ]),
              const SizedBox(height: 28),
              const MSReveal(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Hi Deepali,', style: MS.bodyMuted), SizedBox(height: 2), Text('Ready to scan?', style: MS.display)])),
              const SizedBox(height: 20),
              // Current session: the one number that matters right now.
              MSReveal(index: 1, child: Container(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                decoration: MS.card(),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Text('Current session', style: MS.label),
                    const Spacer(),
                    if (currentSessionDevices > 0) const MSStatusChip.verified(),
                  ]),
                  const SizedBox(height: 8),
                  TweenAnimationBuilder<int>(
                    tween: IntTween(begin: 0, end: currentSessionDevices),
                    duration: const Duration(milliseconds: 520),
                    curve: Curves.easeOutCubic,
                    builder: (_, value, __) => Text('$value', style: MS.metric.copyWith(fontSize: 56)),
                  ),
                  const Text('devices verified', style: MS.bodyMuted),
                ]),
              )),
              const SizedBox(height: 12),
              MSReveal(index: 2, child: Row(children: [
                Expanded(child: MSStatTile(value: '$totalDevicesScanned', label: 'Total scanned')),
                const SizedBox(width: 12),
                Expanded(child: MSStatTile(value: '${recentScans.length}', label: 'Recent trays')),
              ])),
              const SizedBox(height: 28),
              const Text('Recent activity', style: MS.headline),
              const SizedBox(height: 10),
              Container(
                decoration: MS.card(),
                clipBehavior: Clip.antiAlias,
                child: recentScans.isEmpty
                    ? const Padding(padding: EdgeInsets.symmetric(horizontal: 20, vertical: 28), child: Column(children: [Icon(Icons.inventory_2_outlined, color: MS.ink3, size: 28), SizedBox(height: 8), Text('No scans yet', style: MS.headline), SizedBox(height: 2), Text('Scanned trays will show up here.', style: MS.caption)]))
                    : Column(children: [
                        for (var k = 0; k < recentScans.length; k++) ...[
                          if (k > 0) const Divider(indent: 72),
                          _ActivityRow(scan: recentScans[k]),
                        ],
                      ]),
              ),
            ],
          ),
        ),
        // The one primary action, always in thumb reach.
        Container(
          decoration: const BoxDecoration(color: MS.canvas, border: Border(top: BorderSide(color: MS.line))),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: SafeArea(
            top: false,
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton.icon(onPressed: onScan, icon: const Icon(Icons.qr_code_scanner_rounded), label: const Text('Scan tray', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)), style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MS.rMd)))),
            ),
          ),
        ),
      ]);
}

class _ConnectionPill extends StatelessWidget {
  const _ConnectionPill({required this.linked, required this.connecting, required this.onTap});
  final bool linked;
  final bool connecting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = linked ? MS.success : MS.ink2;
    final bg = linked ? MS.successSoft : MS.surface;
    return Material(
      color: bg,
      shape: StadiumBorder(side: BorderSide(color: linked ? Colors.transparent : MS.line)),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (connecting)
              const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: MS.primary))
            else if (linked)
              const MSLiveDot()
            else
              const Icon(Icons.link_rounded, size: 16, color: MS.primary),
            const SizedBox(width: 6),
            Text(connecting ? 'Connecting…' : linked ? 'Laptop linked' : 'Link laptop', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: linked ? fg : MS.primary)),
          ]),
        ),
      ),
    );
  }
}

String _shortDate(DateTime date) => '${date.day} ${_monthName(date.month)}';
String _monthName(int month) => const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][month - 1];
String _time(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  return '$hour:${date.minute.toString().padLeft(2, '0')} ${date.hour < 12 ? 'AM' : 'PM'}';
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.scan});
  final StoredScanSummary scan;

  @override
  Widget build(BuildContext context) {
    final complete = scan.accepted == scan.total;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: MS.sunken, borderRadius: BorderRadius.circular(MS.rSm)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('${scan.createdAt.day}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.05, color: MS.ink)),
            Text(_monthName(scan.createdAt.month), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: MS.ink2)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Tray ${scan.trayNumber}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: MS.ink)),
          const SizedBox(height: 2),
          Text('${_shortDate(scan.createdAt)} · ${_time(scan.createdAt)}', style: MS.caption),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${scan.accepted}/${scan.total}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: MS.ink, fontFeatures: [FontFeature.tabularFigures()])),
          const SizedBox(height: 4),
          complete ? const MSStatusChip.verified() : const MSStatusChip.review(),
        ]),
      ]),
    );
  }
}

class _ReviewBottomAction extends StatelessWidget {
  const _ReviewBottomAction({required this.onNextTray});
  final VoidCallback onNextTray;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: MS.canvas, border: Border(top: BorderSide(color: MS.line))),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton.icon(
                onPressed: onNextTray,
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: const Text('Scan next tray', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MS.rMd))),
              ),
            ),
          ),
        ),
      );
}

class CapturePage extends StatefulWidget {
  const CapturePage({required this.onProcessed, super.key});
  final ValueChanged<VisionScanResult> onProcessed;

  @override
  State<CapturePage> createState() => _CapturePageState();
}

class _CapturePageState extends State<CapturePage> with WidgetsBindingObserver {
  CameraController? controller;
  final ImagePicker picker = ImagePicker();
  Future<void>? cameraInitialization;
  String? cameraError;
  bool processing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    cameraInitialization = initializeCamera();
  }

  Future<void> initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('NoCamera', 'No camera is available on this device.');
      final backCamera = cameras.firstWhere((camera) => camera.lensDirection == CameraLensDirection.back, orElse: () => cameras.first);
      // Dense barcode sheets need as much still-image detail as the device can
      // provide. Vision performs better on the captured photo than on a live
      // preview, so use the highest practical camera preset here.
      final nextController = CameraController(backCamera, ResolutionPreset.veryHigh, enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
      await nextController.initialize();
      if (!mounted) {
        await nextController.dispose();
        return;
      }
      controller = nextController;
      setState(() {});
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(() => cameraError = error.description ?? error.code);
    } catch (error) {
      if (!mounted) return;
      setState(() => cameraError = error.toString());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final activeController = controller;
    if (activeController == null || !activeController.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      activeController.dispose();
      controller = null;
    } else if (state == AppLifecycleState.resumed) {
      cameraInitialization = initializeCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller?.dispose();
    super.dispose();
  }

  Future<void> capture() async {
    final activeController = controller;
    if (activeController == null || !activeController.value.isInitialized || activeController.value.isTakingPicture) return;
    HapticFeedback.mediumImpact();
    XFile photo;
    try {
      photo = await activeController.takePicture();
    } on CameraException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.description ?? 'Could not capture the tray.')));
      return;
    }
    await processImage(photo.path);
  }

  Future<void> choosePhoto() async {
    final photo = await picker.pickImage(source: ImageSource.gallery, imageQuality: 100);
    if (photo != null) await processImage(photo.path);
  }

  Future<void> liveScan() async {
    if (processing) return;
    const layouts = [
      _LiveLayout(rows: 3, columns: 5, label: '15 devices', detail: '3 × 5'),
      _LiveLayout(rows: 4, columns: 6, label: '24 devices', detail: '4 × 6'),
      _LiveLayout(rows: 4, columns: 16, label: '64 devices', detail: '4 × 16'),
      _LiveLayout(rows: 8, columns: 14, label: '112 devices', detail: '8 × 14'),
    ];
    final layout = await showModalBottomSheet<_LiveLayout>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Choose tray layout', style: MS.title),
            const SizedBox(height: 4),
            const Text('Live scan reads every slot for five seconds.', style: MS.bodyMuted),
            const SizedBox(height: 16),
            for (final item in layouts) ...[
              _LiveLayoutTile(layout: item, onTap: () => Navigator.pop(context, item)),
              const SizedBox(height: 8),
            ],
          ]),
        ),
      ),
    );
    if (layout == null || !mounted) return;
    setState(() => processing = true);
    try {
      final result = await VisionScannerService.instance.startLiveScan(rows: layout.rows, columns: layout.columns);
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onProcessed(result);
    } catch (error) {
      if (!mounted) return;
      setState(() => processing = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Live scan unavailable: $error')));
    }
  }

  Future<void> processImage(String imagePath) async {
    if (processing) return;
    setState(() => processing = true);
    try {
      final result = await VisionScannerService.instance.analyzeTray(imagePath);
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onProcessed(result);
    } catch (error) {
      if (!mounted) return;
      setState(() => processing = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not process the tray: $error')));
    }
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: processing ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: processing ? MS.canvas : Colors.black,
          body: processing
              ? const _ProcessingView()
              : Stack(fit: StackFit.expand, children: [
                  _CameraPreview(controller: controller, error: cameraError),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Row(children: [
                          _GlassIconButton(icon: Icons.close_rounded, tooltip: 'Close', onPressed: () => Navigator.of(context).pop()),
                          const Spacer(),
                          const _GlassPill(child: Text('Fit the tray inside the frame', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600))),
                          const Spacer(),
                          const SizedBox(width: 44),
                        ]),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: 0,
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.center, children: [
                          _CaptureIconButton(icon: Icons.photo_library_outlined, label: 'Library', onPressed: choosePhoto),
                          _ShutterButton(enabled: controller?.value.isInitialized == true, onPressed: capture),
                          _CaptureIconButton(icon: Icons.document_scanner_outlined, label: 'Live', onPressed: liveScan),
                        ]),
                      ),
                    ),
                  ),
                ]),
        ),
      );
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), decoration: BoxDecoration(color: const Color(0x8c1b1b1d), borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0x26ffffff))), child: child);
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({required this.icon, required this.tooltip, required this.onPressed});
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => IconButton(onPressed: onPressed, tooltip: tooltip, icon: Icon(icon, size: 22), style: IconButton.styleFrom(backgroundColor: const Color(0x8c1b1b1d), foregroundColor: Colors.white, minimumSize: const Size(44, 44), side: const BorderSide(color: Color(0x26ffffff))));
}

class _LiveLayout {
  final int rows;
  final int columns;
  final String label;
  final String detail;
  const _LiveLayout({required this.rows, required this.columns, required this.label, required this.detail});
}

class _LiveLayoutTile extends StatelessWidget {
  final _LiveLayout layout;
  final VoidCallback onTap;
  const _LiveLayoutTile({required this.layout, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: MS.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MS.rMd), side: const BorderSide(color: MS.line)),
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MS.rMd)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            child: Row(children: [
              Container(width: 40, height: 40, decoration: BoxDecoration(color: MS.primarySoft, borderRadius: BorderRadius.circular(MS.rSm)), child: const Icon(Icons.grid_view_rounded, color: MS.primary, size: 20)),
              const SizedBox(width: 14),
              Expanded(child: Text(layout.label, style: MS.headline)),
              Text(layout.detail, style: const TextStyle(color: MS.ink2, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()])),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right_rounded, color: MS.ink3),
            ]),
          ),
        ),
      );
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.enabled, required this.onPressed});
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Capture tray',
        child: GestureDetector(
          onTap: enabled ? onPressed : null,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: enabled ? 1 : 0.45,
            child: Container(
              width: 80,
              height: 80,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
              child: const DecoratedBox(decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
            ),
          ),
        ),
      );
}

class _CaptureIconButton extends StatelessWidget {
  const _CaptureIconButton({required this.icon, required this.label, required this.onPressed});
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 72,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          IconButton(onPressed: onPressed, tooltip: label, icon: Icon(icon, size: 22), style: IconButton.styleFrom(backgroundColor: const Color(0x8c1b1b1d), foregroundColor: Colors.white, minimumSize: const Size(52, 52), side: const BorderSide(color: Color(0x26ffffff)))),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      );
}

class _CameraPreview extends StatelessWidget {
  const _CameraPreview({required this.controller, required this.error});
  final CameraController? controller;
  final String? error;

  @override
  Widget build(BuildContext context) {
    if (error != null) return _CameraMessage(icon: Icons.no_photography_outlined, title: 'Camera unavailable', detail: error!);
    final activeController = controller;
    if (activeController == null || !activeController.value.isInitialized) return const _CameraMessage(icon: Icons.camera_alt_outlined, title: 'Starting camera…', detail: 'Allow camera access when your phone asks.');
    return Stack(fit: StackFit.expand, children: [
      CameraPreview(activeController),
      IgnorePointer(child: CustomPaint(painter: _TrayGuidePainter())),
    ]);
  }
}

class _CameraMessage extends StatelessWidget {
  const _CameraMessage({required this.icon, required this.title, required this.detail});
  final IconData icon;
  final String title;
  final String detail;
  @override
  Widget build(BuildContext context) => Container(
        color: MS.ink,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: const Color(0xffa1a1a8), size: 40),
                const SizedBox(height: 14),
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(detail, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xffa1a1a8), height: 1.4)),
              ],
            ),
          ),
        ),
      );
}

/// Corner brackets, like the logo's viewfinder, with the outside dimmed.
class _TrayGuidePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(size.width * .08, size.height * .16, size.width * .84, size.height * .6);
    final frame = RRect.fromRectAndRadius(rect, const Radius.circular(20));
    canvas.drawPath(Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), Path()..addRRect(frame)), Paint()..color = const Color(0x661b1b1d));
    final paint = Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 4..strokeCap = StrokeCap.round;
    const arm = 34.0, r = 20.0;
    for (final (corner, dx, dy) in [(rect.topLeft, 1.0, 1.0), (rect.topRight, -1.0, 1.0), (rect.bottomLeft, 1.0, -1.0), (rect.bottomRight, -1.0, -1.0)]) {
      final path = Path()
        ..moveTo(corner.dx, corner.dy + dy * arm)
        ..lineTo(corner.dx, corner.dy + dy * r)
        ..arcToPoint(Offset(corner.dx + dx * r, corner.dy), radius: const Radius.circular(r), clockwise: dx * dy > 0)
        ..lineTo(corner.dx + dx * arm, corner.dy);
      canvas.drawPath(path, paint);
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ProcessingView extends StatefulWidget {
  const _ProcessingView();

  @override
  State<_ProcessingView> createState() => _ProcessingViewState();
}

class _ProcessingViewState extends State<_ProcessingView> with SingleTickerProviderStateMixin {
  late final AnimationController _scanController;
  Timer? _messageTimer;
  int _messageIndex = 0;

  static const _messages = [
    'Finding every barcode in the image',
    'Checking close-up regions for missed labels',
    'Comparing barcode and printed IMEI evidence',
    'Validating the final candidates',
  ];

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat(reverse: true);
    _messageTimer = Timer.periodic(const Duration(milliseconds: 1450), (_) {
      if (mounted) setState(() => _messageIndex = (_messageIndex + 1) % _messages.length);
    });
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
    _scanController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              AnimatedBuilder(
                animation: _scanController,
                builder: (_, __) => Container(
                  width: 176,
                  height: 176,
                  decoration: MS.card(),
                  child: Stack(alignment: Alignment.center, children: [
                    // a 3 × 5 tray of slots, filling in as the line passes
                    Padding(
                      padding: const EdgeInsets.all(28),
                      child: GridView.count(crossAxisCount: 3, mainAxisSpacing: 6, crossAxisSpacing: 6, childAspectRatio: 1.45, physics: const NeverScrollableScrollPhysics(), children: List.generate(15, (k) {
                        final lit = (k ~/ 3) / 4 <= Curves.easeInOut.transform(_scanController.value);
                        return AnimatedContainer(duration: const Duration(milliseconds: 180), decoration: BoxDecoration(color: lit ? MS.primarySoft : MS.sunken, borderRadius: BorderRadius.circular(4), border: Border.all(color: lit ? MS.primary.withValues(alpha: .35) : Colors.transparent)));
                      })),
                    ),
                    Positioned(
                      top: 22 + Curves.easeInOut.transform(_scanController.value) * 130,
                      left: 18,
                      right: 18,
                      child: Container(height: 2, decoration: BoxDecoration(color: MS.primary, borderRadius: BorderRadius.circular(2))),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 28),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: Text(_messages[_messageIndex], key: ValueKey(_messageIndex), textAlign: TextAlign.center, style: MS.title.copyWith(fontSize: 20)),
              ),
              const SizedBox(height: 8),
              const Text('This takes a few seconds while each region is checked.', textAlign: TextAlign.center, style: MS.bodyMuted),
            ]),
          ),
        ),
      );
}

class _ScanPreview extends StatelessWidget {
  const _ScanPreview({required this.imagePath, required this.cells});
  final String imagePath;
  final List<DemoCell> cells;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(MS.rLg),
        child: SizedBox(
          height: 220,
          width: double.infinity,
          child: Stack(fit: StackFit.expand, children: [
            Image.file(File(imagePath), fit: BoxFit.fill, errorBuilder: (_, __, ___) => const ColoredBox(color: MS.sunken, child: Center(child: Text('Scanned image unavailable', style: MS.bodyMuted)))),
            IgnorePointer(child: CustomPaint(painter: _DetectionBoxPainter(cells))),
          ]),
        ),
      );
}

class _DetectionBoxPainter extends CustomPainter {
  const _DetectionBoxPainter(this.cells);
  final List<DemoCell> cells;

  @override
  void paint(Canvas canvas, Size size) {
    for (final cell in cells) {
      // Brighter tints of the status colors, so boxes read over a photo.
      final color = switch (cell.status) {
        CellStatus.accepted => const Color(0xff2fb46e),
        CellStatus.review => const Color(0xffe89a1c),
        CellStatus.retake => const Color(0xffe5484d),
      };
      final paint = Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2.5;
      for (final box in cell.boxes) {
        final rect = Rect.fromLTWH(box.x * size.width, box.y * size.height, box.width * size.width, box.height * size.height);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(3)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DetectionBoxPainter oldDelegate) => oldDelegate.cells != cells;
}

class ReviewPage extends StatefulWidget {
  const ReviewPage({required this.imagePath, required this.trayNumber, required this.cells, required this.rawBarcodeCount, required this.uniqueBarcodeCount, required this.onCellsChanged, required this.onRescan, required this.onNextTray, super.key});
  final String imagePath;
  final int trayNumber;
  final List<DemoCell> cells;
  final int rawBarcodeCount;
  final int uniqueBarcodeCount;
  final ValueChanged<List<DemoCell>> onCellsChanged;
  final VoidCallback onRescan;
  final VoidCallback onNextTray;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  @override
  Widget build(BuildContext context) {
    final accepted = widget.cells.where((cell) => cell.status == CellStatus.accepted).length;
    final unresolved = widget.cells.length - accepted;
    return Scaffold(
      appBar: AppBar(title: Text('Tray ${widget.trayNumber}'), leading: const BackButton()),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        _ScanPreview(imagePath: widget.imagePath, cells: widget.cells),
        const SizedBox(height: 8),
        Text('${widget.uniqueBarcodeCount} unique barcode${widget.uniqueBarcodeCount == 1 ? '' : 's'} across ${widget.rawBarcodeCount} scan passes. Boxes mark the regions used.', style: MS.caption),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: MSStatTile(value: '$accepted', label: 'Verified', tone: MS.success)),
          const SizedBox(width: 12),
          Expanded(child: MSStatTile(value: '$unresolved', label: 'Need review', tone: unresolved == 0 ? MS.ink3 : MS.warning)),
        ]),
        const SizedBox(height: 24),
        Row(children: [
          const Text('Slots', style: MS.headline),
          const Spacer(),
          TextButton.icon(onPressed: widget.onRescan, icon: const Icon(Icons.refresh_rounded, size: 18), label: const Text('Re-scan tray'), style: TextButton.styleFrom(foregroundColor: MS.danger)),
        ]),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: _gridColumns(widget.cells),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 1.05,
          children: widget.cells.map((cell) => _HiFiReviewCell(cell: cell, onTap: () => _showCellDetails(context, cell))).toList(),
        ),
        const SizedBox(height: 10),
        const Text('Tap a slot to see why it was accepted, or to correct it.', style: MS.caption, textAlign: TextAlign.center),
      ]),
      bottomNavigationBar: _ReviewBottomAction(onNextTray: widget.onNextTray),
    );
  }

  int _gridColumns(List<DemoCell> trayCells) {
    final columns = trayCells.map((cell) => RegExp(r'C(\d+)$').firstMatch(cell.position)?.group(1)).whereType<String>().map(int.parse).fold<int>(0, (max, value) => value > max ? value : max);
    if (columns > 0) return columns.clamp(1, 5);
    return trayCells.length.clamp(1, 4);
  }

  void _showCellDetails(BuildContext context, DemoCell cell) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(cell.position, style: MS.title),
                const SizedBox(width: 10),
                _chipFor(cell.status),
              ]),
              const SizedBox(height: 6),
              Text(cell.reason, style: MS.bodyMuted),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(color: MS.sunken, borderRadius: BorderRadius.circular(MS.rMd)),
                child: Text(cell.imei ?? 'No detected value', style: cell.imei == null ? MS.bodyMuted : MS.imei.copyWith(fontSize: 20, letterSpacing: 1)),
              ),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () async { Navigator.pop(context); await _editCell(cell); }, child: const Text('Correct value'))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton(onPressed: () => Navigator.pop(context), child: Text(cell.status == CellStatus.accepted ? 'Done' : 'Retake'))),
              ]),
            ]),
          ),
        ),
      );

  Future<void> _editCell(DemoCell cell) async {
    final controller = TextEditingController(text: cell.imei ?? '');
    final value = await showDialog<String>(context: context, builder: (_) => AlertDialog(title: Text('Correct ${cell.position}'), content: TextField(controller: controller, autofocus: true, keyboardType: TextInputType.number, maxLength: 15, style: MS.imei.copyWith(fontSize: 18, letterSpacing: 1), decoration: const InputDecoration(labelText: '15-digit IMEI')), actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Save'))]));
    controller.dispose();
    final digits = value?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (digits.length != 15 || !mounted) return;
    final updated = widget.cells.map((item) => item.position == cell.position ? DemoCell(item.position, CellStatus.accepted, digits, 'Manually corrected', source: 'manual', confidence: 1, boxes: item.boxes) : item).toList(growable: false);
    widget.onCellsChanged(updated);
    setState(() {});
  }
}

Widget _chipFor(CellStatus status) => switch (status) {
      CellStatus.accepted => const MSStatusChip.verified(),
      CellStatus.review => const MSStatusChip.review(),
      CellStatus.retake => const MSStatusChip.retake(),
    };

class _HiFiReviewCell extends StatelessWidget {
  const _HiFiReviewCell({required this.cell, required this.onTap});
  final DemoCell cell;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (fg, bg, icon) = switch (cell.status) {
      CellStatus.accepted => (MS.success, MS.surface, Icons.check_circle_rounded),
      CellStatus.review => (MS.warning, MS.warningSoft, Icons.error_rounded),
      CellStatus.retake => (MS.danger, MS.dangerSoft, Icons.replay_circle_filled_rounded),
    };
    final imei = cell.imei;
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MS.rSm), side: BorderSide(color: cell.status == CellStatus.accepted ? MS.line : fg.withValues(alpha: .28))),
      child: InkWell(
        onTap: onTap,
        customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MS.rSm)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(7, 7, 7, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(cell.position, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: MS.ink2))),
              Icon(icon, size: 13, color: fg),
            ]),
            const Spacer(),
            // IMEI split 8 + 7 so it fits narrow slots without ellipsis
            if (imei != null && cell.status == CellStatus.accepted)
              Text(imei.length == 15 ? '${imei.substring(0, 8)}\n${imei.substring(8)}' : imei, maxLines: 2, style: MS.imei.copyWith(fontSize: 10, height: 1.25))
            else
              Text(cell.status == CellStatus.review ? 'Review' : 'Retake', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
          ]),
        ),
      ),
    );
  }
}
