import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/cozy_palette.dart';
import 'mochi_mascot.dart';
import 'stamp_button.dart';

/// Draggable pocket mascot widget floating bottom-right; tap opens Quick Guide.
class FloatingMochiPocket extends StatefulWidget {
  const FloatingMochiPocket({super.key});

  @override
  State<FloatingMochiPocket> createState() => _FloatingMochiPocketState();
}

class _FloatingMochiPocketState extends State<FloatingMochiPocket> {
  double _right = 14;
  double _bottom = 14;

  void _openQuickGuide(BuildContext context) {
    final p = context.cozy;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const MochiMascot(size: 56, mood: MochiMood.focus),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Chào bạn, Mochi đây!',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: p.ink,
                          ),
                        ),
                        Text(
                          'Cách dùng app cực dễ chỉ với 4 bước nhỏ.',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: p.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _GuideStep(
                step: '1',
                color: p.pastelSage,
                icon: Icons.inbox_rounded,
                title: 'Ghi nhanh vào "Việc."',
                desc: 'Nảy ra ý gì cứ gõ tiêu đề vào ô trên cùng rồi bấm Thêm — khỏi sợ quên.',
              ),
              const SizedBox(height: 8),
              _GuideStep(
                step: '2',
                color: p.pastelSky,
                icon: Icons.calendar_view_day_rounded,
                title: 'Xếp giờ ở "Lịch."',
                desc: 'Bấm nút hộp ở góc trên Lịch để chọn việc chưa xếp rồi gán khung giờ trong ngày.',
              ),
              const SizedBox(height: 8),
              _GuideStep(
                step: '3',
                color: p.pastelHoney,
                icon: Icons.timer_rounded,
                title: 'Bấm "Tập trung."',
                desc: 'Chọn Pomodoro 25 phút và bắt đầu. Tắt app giữa chừng mở lại vẫn nhớ đúng giờ!',
              ),
              const SizedBox(height: 8),
              _GuideStep(
                step: '4',
                color: p.pastelPeach,
                icon: Icons.today_rounded,
                title: 'Xem thành quả ở "Hôm nay."',
                desc: 'Cốc nước đầy dần theo % mục tiêu, dây 7 lá cờ giữ nhịp mỗi ngày. Chạm bé mèo để xoa đầu!',
              ),
              const SizedBox(height: 16),
              Text(
                'Đi nhanh tới:',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.inkMuted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StampButton(
                    onPressed: () {
                      Navigator.pop(sheetCtx);
                      context.go('/tasks');
                    },
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_task_rounded, size: 17),
                        SizedBox(width: 6),
                        Text('Thêm việc'),
                      ],
                    ),
                  ),
                  StampButton(
                    backgroundColor: p.accent,
                    foregroundColor: const Color(0xFF2B220B),
                    onPressed: () {
                      Navigator.pop(sheetCtx);
                      context.go('/timer');
                    },
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.play_arrow_rounded, size: 18),
                        SizedBox(width: 4),
                        Text('Tập trung 25p'),
                      ],
                    ),
                  ),
                  StampButton(
                    backgroundColor: p.card,
                    foregroundColor: p.ink,
                    borderColor: p.border,
                    shadowColor: p.shadowHard,
                    onPressed: () {
                      Navigator.pop(sheetCtx);
                      context.go('/settings');
                    },
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.palette_outlined, size: 17),
                        SizedBox(width: 6),
                        Text('Đổi màu'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.cozy;
    final screen = MediaQuery.sizeOf(context);
    return Positioned(
      right: _right.clamp(8.0, (screen.width - 72).clamp(8.0, 2000.0)),
      bottom: _bottom.clamp(8.0, (screen.height - 180).clamp(8.0, 2000.0)),
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            _right -= details.delta.dx;
            _bottom -= details.delta.dy;
          });
        },
        onTap: () => _openQuickGuide(context),
        child: Tooltip(
          message: 'Bấm để xem hướng dẫn (kéo thả được!)',
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: p.pastelHoney,
              shape: BoxShape.circle,
              border: Border.all(color: p.ink, width: 2),
              boxShadow: [
                BoxShadow(
                  color: p.shadowHard,
                  offset: const Offset(0, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: const Center(
              child: MochiMascot(size: 40, mood: MochiMood.peek),
            ),
          ),
        ),
      ),
    );
  }
}

class _GuideStep extends StatelessWidget {
  const _GuideStep({
    required this.step,
    required this.color,
    required this.icon,
    required this.title,
    required this.desc,
  });

  final String step;
  final Color color;
  final IconData icon;
  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    final p = context.cozy;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border, width: 1.4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: p.card,
              shape: BoxShape.circle,
              border: Border.all(color: p.ink, width: 1.5),
            ),
            child: Center(
              child: Text(
                step,
                style: TextStyle(fontWeight: FontWeight.w900, color: p.ink),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 16, color: p.ink),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                          color: p.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w600,
                    color: p.inkMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
