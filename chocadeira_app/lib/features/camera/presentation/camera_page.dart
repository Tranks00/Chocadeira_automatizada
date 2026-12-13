import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/services/firebase_service.dart';
import '../../../shared/models/photo_model.dart';
import '../../dashboard/bloc/dashboard_bloc.dart';
import '../../dashboard/bloc/dashboard_state.dart';

class CameraPage extends StatefulWidget {
  const CameraPage({super.key});

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> {
  bool _requesting = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Text(
                AppStrings.cameraTitle,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 20),

              // Área da foto principal — carrega última foto do Firebase
              StreamBuilder<CameraStateModel>(
                stream: FirebaseService.instance.cameraStream,
                builder: (context, snapshot) {
                  final lastUrl = snapshot.data?.lastPhotoUrl;
                  final lastTs = snapshot.data?.lastPhotoTimestamp;
                  return _buildMainPhotoArea(lastUrl, lastTs);
                },
              ),
              const SizedBox(height: 16),

              // Botão solicitar foto + Info de segurança (com trava de temperatura e lâmpadas)
              BlocBuilder<DashboardBloc, DashboardState>(
                builder: (context, dashState) {
                  final temp = dashState.telemetry?.temperature;
                  final actuator = dashState.actuator;
                  final lampsOn = (actuator?.lamp1On ?? false) ||
                      (actuator?.lamp2On ?? false);
                  final tempHigh = temp != null && temp >= 37.8;
                  final isLocked = !lampsOn || tempHigh;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildRequestButton(
                        isLocked: isLocked,
                        lampsOn: lampsOn,
                        temp: temp,
                      ),
                      const SizedBox(height: 24),
                      _buildSecurityInfo(
                        isLocked: isLocked,
                        lampsOn: lampsOn,
                        temp: temp,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),

              // Label histórico
              Text(
                AppStrings.photoHistory.toUpperCase(),
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 12),

              // Grade de fotos — carrega histórico do Firebase
              Expanded(
                child: StreamBuilder<List<PhotoModel>>(
                  stream: FirebaseService.instance.photoHistoryStream,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final photos = snapshot.data ?? [];
                    if (photos.isEmpty) {
                      return _buildEmptyHistory();
                    }
                    return _buildPhotoGrid(photos);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMainPhotoArea(String? photoUrl, DateTime? timestamp) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.accent.withOpacity(0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withOpacity(0.08),
            blurRadius: 20,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            // Conteúdo principal
            if (photoUrl != null && photoUrl.isNotEmpty)
              _buildNetworkImage(photoUrl, height: 220)
            else
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.camera_alt_rounded,
                        color: AppColors.accent,
                        size: 40,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppStrings.noPhotoYet,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Solicite uma foto para visualizar os ovos',
                      style: TextStyle(
                        color: AppColors.textDisabled,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

            // Timestamp da foto
            if (timestamp != null)
              Positioned(
                bottom: 10,
                right: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _formatTimestamp(timestamp),
                    style: const TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ),
              ),

            // Cantos decorativos
            Positioned(top: 12, left: 12, child: _CameraCorner()),
            Positioned(top: 12, right: 12, child: _CameraCorner(flipX: true)),
            Positioned(bottom: 12, left: 12, child: _CameraCorner(flipY: true)),
            Positioned(
                bottom: 12,
                right: 12,
                child: _CameraCorner(flipX: true, flipY: true)),
          ],
        ),
      ),
    );
  }

  Widget _buildNetworkImage(String url, {double? height}) {
    return Image.network(
      url,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      loadingBuilder: (_, child, progress) {
        if (progress == null) return child;
        return Center(
          child: CircularProgressIndicator(
            value: progress.expectedTotalBytes != null
                ? progress.cumulativeBytesLoaded /
                    progress.expectedTotalBytes!
                : null,
            color: AppColors.accent,
          ),
        );
      },
      errorBuilder: (_, __, ___) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.broken_image_rounded,
                color: AppColors.textDisabled, size: 36),
            const SizedBox(height: 8),
            Text('Erro ao carregar imagem',
                style: TextStyle(color: AppColors.textDisabled, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoGrid(List<PhotoModel> photos) {
    // Carrega as datas de ciclo do Firebase para agrupar por barcada real
    return FutureBuilder<List<DateTime>>(
      future: FirebaseService.instance.getCycleStartDates(),
      builder: (context, snapshot) {
        final cycleDates = snapshot.data ?? [];
        
        // Agrupa fotos por barcada usando as datas de início dos ciclos
        final Map<String, List<PhotoModel>> batches = {};

        if (cycleDates.isEmpty) {
          // Sem ciclos definidos: todas as fotos em Ninhada 1
          batches['Ninhada 1'] = photos;
        } else {
          // Filtra ciclos de teste (< 10 dias) para numeração correta das ninhadas.
          // A última data (ninhada atual) é sempre incluída.
          const int minCycleDays = 10;
          final validDates = <DateTime>[];
          for (int i = 0; i < cycleDates.length; i++) {
            final isLast = i == cycleDates.length - 1;
            if (isLast) {
              validDates.add(cycleDates[i]); // ninhada atual sempre inclusa
            } else {
              final next = cycleDates[i + 1];
              if (next.difference(cycleDates[i]).inDays >= minCycleDays) {
                validDates.add(cycleDates[i]);
              }
            }
          }
          if (validDates.isEmpty) validDates.add(cycleDates.last);

          // Ordena fotos da mais antiga para mais recente para classificar
          final sorted = List<PhotoModel>.from(photos)
            ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

          for (final photo in sorted) {
            // Encontra a qual ninhada esta foto pertence (mínimo Ninhada 1)
            int cycleIndex = 1;
            for (int i = validDates.length - 1; i >= 0; i--) {
              if (!photo.timestamp.isBefore(validDates[i])) {
                cycleIndex = i + 1;
                break;
              }
            }
            final label = 'Ninhada $cycleIndex';
            batches.putIfAbsent(label, () => []).add(photo);
          }
        }

        // Ordena: ninhada mais recente primeiro
        final batchKeys = batches.keys.toList()
          ..sort((a, b) => b.compareTo(a));
        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          itemCount: batchKeys.length,
          itemBuilder: (context, sectionIndex) {
            final label = batchKeys[sectionIndex];
            final sectionPhotos = batches[label]!
              ..sort((a, b) => b.timestamp.compareTo(a.timestamp)); // recente primeiro

            // Pega a data de início correspondente para exibir
            String dateLabel = '';
            if (cycleDates.isNotEmpty) {
              // Extrai número do label "Barcada X"
              final numStr = label.replaceAll(RegExp(r'[^0-9]'), '');
              final idx = int.tryParse(numStr);
              if (idx != null && idx > 0 && idx <= cycleDates.length) {
                final d = cycleDates[idx - 1];
                dateLabel = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
              }
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Cabeçalho da barcada
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.primary.withOpacity(0.3)),
                        ),
                        child: Text(
                          label,   // já é 'Ninhada X'
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (dateLabel.isNotEmpty)
                        Text(
                          'Início: $dateLabel',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      const Spacer(),
                      Text(
                        '${sectionPhotos.length} foto${sectionPhotos.length != 1 ? 's' : ''}',
                        style: TextStyle(
                          color: AppColors.textDisabled,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                // Grade de fotos da barcada
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                  ),
                  itemCount: sectionPhotos.length,
                  itemBuilder: (context, index) {
                    final photo = sectionPhotos[index];
                    return GestureDetector(
                      onTap: () => _openPhotoDetail(context, photo),
                      onLongPress: () => _confirmDelete(context, photo),
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _buildNetworkImage(_toThumbnailUrl(photo.url)),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4, vertical: 3),
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                      colors: [Colors.black87, Colors.transparent],
                                    ),
                                  ),
                                  child: Text(
                                    _formatTimestampShort(photo.timestamp),
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 8),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }


  Widget _buildEmptyHistory() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.photo_library_outlined,
              color: AppColors.textDisabled, size: 48),
          const SizedBox(height: 12),
          Text(
            'Nenhuma foto no histórico',
            style:
                TextStyle(color: AppColors.textSecondary, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            'Solicite uma foto para começar',
            style:
                TextStyle(color: AppColors.textDisabled, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestButton({
    required bool isLocked,
    required bool lampsOn,
    required double? temp,
  }) {
    final disabled = _requesting || isLocked;

    String buttonLabel;
    if (_requesting) {
      buttonLabel = AppStrings.photoRequested;
    } else if (!lampsOn) {
      buttonLabel = 'Bloqueado (Lâmpadas apagadas)';
    } else if (temp != null && temp >= 37.8) {
      buttonLabel = 'Bloqueado (Temp. >= 37,8°C)';
    } else {
      buttonLabel = AppStrings.requestPhoto;
    }

    return SizedBox(
      width: double.infinity,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        decoration: BoxDecoration(
          gradient: disabled ? null : AppColors.primaryGradient,
          color: disabled ? AppColors.surface : null,
          borderRadius: BorderRadius.circular(14),
          border: isLocked
              ? Border.all(color: AppColors.warning.withOpacity(0.4))
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: disabled
                ? () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          !lampsOn
                              ? 'Aguarde as lâmpadas acenderem (temp < 37,8°C) para tirar foto.'
                              : 'Trava térmica ativa (temp >= 37,8°C). Aguarde o resfriamento.',
                        ),
                        backgroundColor: AppColors.warning,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                : () => _requestPhoto(isLocked: isLocked),
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_requesting)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Icon(
                      isLocked
                          ? Icons.lock_outline_rounded
                          : Icons.camera_enhance_rounded,
                      color: disabled ? AppColors.warning : Colors.black,
                      size: 18,
                    ),
                  const SizedBox(width: 10),
                  Text(
                    buttonLabel,
                    style: TextStyle(
                      color: disabled
                          ? AppColors.textSecondary
                          : Colors.black,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSecurityInfo({
    required bool isLocked,
    required bool lampsOn,
    required double? temp,
  }) {
    final statusColor = isLocked ? AppColors.warning : AppColors.info;
    final tempStr = temp != null ? '${temp.toStringAsFixed(1)}°C' : '--';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: statusColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          Icon(
            isLocked ? Icons.warning_amber_rounded : Icons.security_rounded,
            color: statusColor,
            size: 16,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isLocked
                  ? 'Trava de segurança ativa (Temp: $tempStr | Lâmpadas: ${lampsOn ? "ACESAS" : "APAGADAS"}): a foto só é permitida com temperatura < 37,8°C e lâmpadas acesas.'
                  : 'Trava de segurança liberada (Temp: $tempStr | Lâmpadas acesas): pronto para capturar foto.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _requestPhoto({required bool isLocked}) async {
    if (isLocked) return;
    setState(() => _requesting = true);
    final ok = await FirebaseService.instance.requestPhoto();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Foto bloqueada: aguarde as lâmpadas acenderem e temperatura < 37,8°C.',
          ),
          backgroundColor: AppColors.warning,
          behavior: SnackBarBehavior.floating,
        ),
      );
      setState(() => _requesting = false);
      return;
    }
    await Future.delayed(const Duration(seconds: 3));
    if (mounted) setState(() => _requesting = false);
  }

  void _openPhotoDetail(BuildContext context, PhotoModel photo) {
    showDialog(
      context: context,
      builder: (dlgCtx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Barra superior
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Text(
                    _formatTimestamp(photo.timestamp),
                    style: const TextStyle(
                        color: Colors.white70, fontSize: 12),
                  ),
                  if (photo.incubationDay > 0) ...[  
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Dia ${photo.incubationDay}',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 10),
                      ),
                    ),
                  ],
                  const Spacer(),
                  // Botão deletar
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded,
                        color: Colors.red),
                    tooltip: 'Apagar foto',
                    onPressed: () {
                      Navigator.pop(dlgCtx);  // fecha dialog de detalhe
                      Future.delayed(
                        const Duration(milliseconds: 150),
                        () => _confirmDelete(context, photo),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(dlgCtx),
                  ),
                ],
              ),
            ),
            // Imagem
            ClipRRect(
              child: _buildNetworkImage(_toThumbnailUrl(photo.url)),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, PhotoModel photo) {
    showDialog(
      context: context,
      builder: (confirmCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Apagar foto?',
            style: TextStyle(color: AppColors.textPrimary)),
        content: Text(
          'A foto de ${_formatTimestamp(photo.timestamp)} será removida do histórico.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(confirmCtx),
            child: Text('Cancelar',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(confirmCtx);
              await FirebaseService.instance.deletePhoto(photo.firebaseKey);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Foto apagada do histórico')),
                );
              }
            },
            child: const Text('Apagar',
                style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  /// Converte URL do Drive para formato thumbnail (funciona sem redirect)
  String _toThumbnailUrl(String url) {
    // Já está no formato correto
    if (url.contains('thumbnail')) return url;
    // Converte uc?export=view&id=FILE_ID
    final match = RegExp(r'id=([^&]+)').firstMatch(url);
    if (match != null) {
      return 'https://drive.google.com/thumbnail?id=${match.group(1)}&sz=w1200';
    }
    return url;
  }

  String _formatTimestamp(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/'
        '${dt.month.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }

  String _formatTimestampShort(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}h';
  }
}

/// Canto decorativo estilo câmera
class _CameraCorner extends StatelessWidget {
  final bool flipX;
  final bool flipY;

  const _CameraCorner({this.flipX = false, this.flipY = false});

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scaleX: flipX ? -1 : 1,
      scaleY: flipY ? -1 : 1,
      child: SizedBox(
        width: 20,
        height: 20,
        child: CustomPaint(
          painter: _CornerPainter(),
        ),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.accent
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(Offset.zero, Offset(size.width, 0), paint);
    canvas.drawLine(Offset.zero, Offset(0, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
