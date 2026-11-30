import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'models.dart';
import 'study_models.dart' show matchesSearch;
import 'study_ui.dart';

/// Bibliographic facts only. No publisher text, test bank, covers or book files.
class IranianReference {
  const IranianReference({
    required this.id,
    required this.title,
    required this.author,
    required this.publisher,
    required this.subject,
    required this.sourceLabel,
    required this.url,
  });
  final String id, title, author, publisher, subject, sourceLabel, url;
  String get bibliography =>
      '$title\nنویسنده: $author\nناشر: $publisher\nموضوع: $subject\nمنبع معرفی: $sourceLabel\n$url\nاین مدخل فقط معرفی کتاب است؛ متن کتاب و سوالات ناشر در اپ موجود نیست. مشخصات چاپ و اصلاحات قوانین را پیش از استفاده بررسی کنید.';
}

const iranianReferences = <IranianReference>[
  IranianReference(
    id: 'shams-foundation-1',
    title: 'آیین دادرسی مدنی دوره بنیادین، جلد اول',
    author: 'عبدالله شمس',
    publisher: 'دراک',
    subject: 'آیین دادرسی مدنی',
    sourceLabel: 'فروشگاه هوالوکیل',
    url:
        'https://www.hovalvakil.com/product/504/%D8%A2%DB%8C%DB%8C%D9%86-%D8%AF%D8%A7%D8%AF%D8%B1%D8%B3%DB%8C-%D9%85%D8%AF%D9%86%DB%8C-%D8%AF%D9%88%D8%B1%D9%87-%D8%A8%D9%86%DB%8C%D8%A7%D8%AF%DB%8C%D9%86-%D8%AC%D9%84%D8%AF-%D8%A7%D9%88%D9%84',
  ),
  IranianReference(
    id: 'shams-advanced-2',
    title: 'آیین دادرسی مدنی دوره پیشرفته، جلد دوم',
    author: 'عبدالله شمس',
    publisher: 'دراک',
    subject: 'آیین دادرسی مدنی',
    sourceLabel: 'فروشگاه هوالوکیل',
    url:
        'https://www.hovalvakil.com/product/502/%D8%A2%DB%8C%DB%8C%D9%86-%D8%AF%D8%A7%D8%AF%D8%B1%D8%B3%DB%8C-%D9%85%D8%AF%D9%86%DB%8C-%D8%AF%D9%88%D8%B1%D9%87-%D9%BE%DB%8C%D8%B4%D8%B1%D9%81%D8%AA%D9%87-%D8%AC%D9%84%D8%AF-%D8%AF%D9%88%D9%85',
  ),
  IranianReference(
    id: 'safaei-emami-family',
    title: 'مختصر حقوق خانواده، ویرایش ششم',
    author: 'سید حسین صفایی و اسدالله امامی',
    publisher: 'بنیاد حقوقی میزان',
    subject: 'حقوق خانواده',
    sourceLabel: 'فروشگاه کتاب رشد',
    url:
        'https://roshdbook.com/product/%D9%85%D8%AE%D8%AA%D8%B5%D8%B1-%D8%AD%D9%82%D9%88%D9%82-%D8%AE%D8%A7%D9%86%D9%88%D8%A7%D8%AF%D9%87/',
  ),
  IranianReference(
    id: 'khaleghi-criminal-2',
    title: 'آیین دادرسی کیفری، جلد دوم',
    author: 'علی خالقی',
    publisher: 'پژوهشکده حقوقی شهر دانش',
    subject: 'آیین دادرسی کیفری',
    sourceLabel: 'وبگاه ناشر، شهر دانش',
    url: 'https://pub.sdil.ac.ir/book_402823.html',
  ),
];

List<IranianReference> findIranianReferences(
  String query, {
  String? subject,
}) => iranianReferences
    .where(
      (book) =>
          (subject == null || book.subject == subject) &&
          matchesSearch(
            '${book.title} ${book.author} ${book.publisher} ${book.subject}',
            query,
          ),
    )
    .toList(growable: false);

void openIranianReferences(BuildContext context) => Navigator.of(context).push(
  MaterialPageRoute<void>(builder: (_) => const IranianReferencesScreen()),
);

class IranianReferencesEntry extends StatelessWidget {
  const IranianReferencesEntry({super.key});
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.local_library_outlined),
      title: const Text('کتاب های اساتید ایرانی'),
      subtitle: Text(
        '${fa(iranianReferences.length)} معرفی کتاب با مشخصات نویسنده و ناشر؛ نه فایل کامل کتاب',
      ),
      trailing: const Icon(Icons.chevron_left_rounded),
      onTap: () => openIranianReferences(context),
    ),
  );
}

class IranianReferencesScreen extends StatefulWidget {
  const IranianReferencesScreen({super.key});
  @override
  State<IranianReferencesScreen> createState() =>
      _IranianReferencesScreenState();
}

class _IranianReferencesScreenState extends State<IranianReferencesScreen> {
  String query = '';
  String? subject;
  @override
  Widget build(BuildContext context) {
    final items = findIranianReferences(query, subject: subject);
    return Scaffold(
      appBar: AppBar(title: const Text('کتاب های اساتید ایرانی')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: ListView.builder(
              padding: const EdgeInsets.all(18),
              itemCount: items.length + 1,
              itemBuilder: (context, index) {
                if (index == 0)
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'معرفی منابع حقوق ایران',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'این فهرست، مشخصات کتاب و نشانی صفحه ناشر یا فروشگاه را معرفی میکند. متن کامل، فایل کتاب و بانک تست این آثار در اپ قرار نگرفته است و مجوز بازنشر آنها دریافت نشده است. خرید کتاب به تنهایی اجازه انتشار آن در اپ نیست.',
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        key: const ValueKey('reference-query'),
                        decoration: const InputDecoration(
                          labelText: 'عنوان، استاد یا ناشر',
                          prefixIcon: Icon(Icons.search),
                        ),
                        onChanged: (value) => setState(() => query = value),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          ChoiceChip(
                            label: const Text('همه موضوع ها'),
                            selected: subject == null,
                            onSelected: (_) => setState(() => subject = null),
                          ),
                          for (final value
                              in iranianReferences
                                  .map((b) => b.subject)
                                  .toSet())
                            ChoiceChip(
                              label: Text(value),
                              selected: subject == value,
                              onSelected: (_) =>
                                  setState(() => subject = value),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text('${fa(items.length)} منبع'),
                      ),
                      if (items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(18),
                          child: Text('منبعی با این عبارت و موضوع پیدا نشد.'),
                        ),
                    ],
                  );
                final book = items[index - 1];
                return Card(
                  key: ValueKey('reference-${book.id}'),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          book.title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'نویسنده: ${book.author}\nناشر: ${book.publisher}\nموضوع: ${book.subject}',
                        ),
                        const SizedBox(height: 10),
                        Text('منبع معرفی: ${book.sourceLabel}'),
                        const Text(
                          'برای بررسی چاپ و تهیه کتاب، پیوند را کپی و در مرورگر باز کنید. موجودی، قیمت و آخرین چاپ در اپ تضمین نمیشود.',
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            TextButton.icon(
                              icon: const Icon(Icons.copy_outlined),
                              label: const Text('کپی پیوند معرفی و تهیه'),
                              onPressed: () => studyAction(context, () async {
                                await Clipboard.setData(
                                  ClipboardData(text: book.url),
                                );
                                if (context.mounted)
                                  studyMessage(
                                    context,
                                    'پیوند صفحه معرفی کپی شد.',
                                  );
                              }),
                            ),
                            TextButton.icon(
                              icon: const Icon(Icons.ios_share_rounded),
                              label: const Text('اشتراک مشخصات منبع'),
                              onPressed: () => studyAction(context, () async {
                                await SharePlus.instance.share(
                                  ShareParams(text: book.bibliography),
                                );
                              }),
                            ),
                          ],
                        ),
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: const Text('نشانی و شرایط استفاده'),
                          children: [
                            SelectableText(
                              book.url,
                              textDirection: TextDirection.ltr,
                            ),
                            const Text(
                              'این مدخل معرفی کتاب است، نه تایید پاسخ سوال یا مجوز برداشت متن. برای طراحی سوال بر پایه این اثر باید نسخه دقیق و صفحه بررسی و حق استفاده روشن شود.',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
