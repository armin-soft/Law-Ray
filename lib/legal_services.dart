import 'package:flutter/material.dart';
import 'adaptive.dart';
import 'design_system.dart';
import 'main.dart' show LawDirectoryView, ExamsPage, LibraryPage;
import 'models.dart';
import 'iranian_references.dart';

/// Direct entry points, including honest empty states; no bundled competitor data.
class LegalServices extends StatelessWidget {
  const LegalServices({super.key, required this.data, required this.onManage});
  final Content data;
  final VoidCallback onManage;

  void _open(BuildContext context, String title, Widget child) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget documentPage(LegalDocumentKind kind) => Column(
      children: [
        if (!data.laws.any((law) => law.kind == kind))
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text(
                  'برای این بخش مدرکی در بانک فعلی وجود ندارد. محتوای دارای منبع و مجوز وارد کنید.',
                ),
                TextButton.icon(
                  onPressed: onManage,
                  icon: const Icon(Icons.file_open_outlined),
                  label: const Text('منبع و ورود محتوا'),
                ),
              ],
            ),
          ),
        Expanded(
          child: LawDirectoryView(data: data, initialKind: kind),
        ),
      ],
    );
    final entries =
        <({String title, String detail, IconData icon, VoidCallback action})>[
          for (final kind in LegalDocumentKind.values)
            (
              title: kind.label,
              detail:
                  '${fa(data.laws.where((law) => law.kind == kind).length)} مدرک در بانک شما',
              icon: switch (kind) {
                LegalDocumentKind.statute => Icons.balance_outlined,
                LegalDocumentKind.judgment => Icons.gavel_rounded,
                LegalDocumentKind.advisory => Icons.forum_outlined,
              },
              action: () => _open(context, kind.label, documentPage(kind)),
            ),
          (
            title: 'آزمون و تمرین',
            detail: '${fa(data.exams.length)} آزمون در بانک شما',
            icon: Icons.assignment_outlined,
            action: () => _open(
              context,
              'آزمون و تمرین',
              SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: ExamsPage(data: data),
              ),
            ),
          ),
          (
            title: 'کتابخانه حقوقی',
            detail: '${fa(data.books.length)} مجموعه متنی در بانک شما',
            icon: Icons.menu_book_outlined,
            action: () => _open(
              context,
              'کتابخانه حقوقی',
              SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: LibraryPage(data: data),
              ),
            ),
          ),
          (
            title: 'منبع و ورود محتوا',
            detail: 'منبع، تاریخ و مجوز بانک',
            icon: Icons.source_outlined,
            action: onManage,
          ),
        ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const IranianReferencesEntry(),
        const SizedBox(height: 16),
        const WorkspaceHeading(
          'دسترسی حقوقی',
          subtitle: 'از مرجع تا مطالعه و آزمون، مستقیم وارد شوید.',
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = adaptiveItemWidth(
              context,
              constraints.maxWidth,
              minimumWidth: 138,
              maximum: 3,
              spacing: 12,
            );
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final entry in entries)
                  SizedBox(
                    width: width,
                    child: Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: entry.action,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: StudioColors.mint,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  entry.icon,
                                  color: StudioColors.jade,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                entry.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                entry.detail,
                                style: const TextStyle(
                                  color: StudioColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        const Text(
          'مطالعه متن و جستجو پس از ورود بانک، آفلاین است. خواندن صوتی با موتور گفتار دستگاه انجام میشود و به نصب صدای فارسی وابسته است.',
          style: TextStyle(
            color: StudioColors.muted,
            fontSize: 12,
            height: 1.9,
          ),
        ),
      ],
    );
  }
}
