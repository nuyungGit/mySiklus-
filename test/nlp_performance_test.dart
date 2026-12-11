import 'package:flutter_test/flutter_test.dart';
import 'package:mysiklus/features/fiqh/data/sources/default_fiqh_corpus.dart';
import 'package:mysiklus/features/fiqh/domain/nlp/tfidf_engine.dart';

class _NlpEvalCase {
  final String query;
  final Set<String> relevantIds;
  final bool expectZeroMatch;

  const _NlpEvalCase({
    required this.query,
    required this.relevantIds,
    this.expectZeroMatch = false,
  });
}

void main() {
  group('Pengujian Performa Mesin NLP (TF-IDF & Cosine Similarity)', () {
    late TfidfEngine engine;

    setUpAll(() {
      engine = TfidfEngine(articles: DefaultFiqhCorpus.articles);
    });

    test('Evaluasi 20 kueri uji (Latency, Precision, Recall, F1-Score, & Zero-Match)', () {
      expect(DefaultFiqhCorpus.articles.length, 12);

      const testCases = <_NlpEvalCase>[
        _NlpEvalCase(
          query: 'batas minimal dan maksimal haid berapa hari',
          relevantIds: {'art-001'},
        ),
        _NlpEvalCase(
          query: 'darah keluar lebih dari 15 hari',
          relevantIds: {'art-001', 'art-005'},
        ),
        _NlpEvalCase(
          query: 'tanda suci haid sudah bersih pakai kapas',
          relevantIds: {'art-002'},
        ),
        _NlpEvalCase(
          query: 'keluar cairan putih setelah haid',
          relevantIds: {'art-002'},
        ),
        _NlpEvalCase(
          query: 'minimal masa suci antara dua haid',
          relevantIds: {'art-003'},
        ),
        _NlpEvalCase(
          query: 'keluar darah lagi sebelum 15 hari suci',
          relevantIds: {'art-003'},
        ),
        _NlpEvalCase(
          query: 'darah haid terputus berhenti lalu keluar lagi',
          relevantIds: {'art-004'},
        ),
        _NlpEvalCase(
          query: 'apa itu darah istihadah dan mustahadhah',
          relevantIds: {'art-005'},
        ),
        _NlpEvalCase(
          query: 'cara wudhu dan salat saat istihadah',
          relevantIds: {'art-006'},
        ),
        _NlpEvalCase(
          query: 'tata cara dan niat mandi wajib setelah haid',
          relevantIds: {'art-007'},
        ),
        _NlpEvalCase(
          query: 'hukum flek cokelat dan kuning sebelum suci',
          relevantIds: {'art-008'},
        ),
        _NlpEvalCase(
          query: 'wajib qadha puasa ramadan yang ditinggal haid',
          relevantIds: {'art-009'},
        ),
        _NlpEvalCase(
          query: 'apakah salat yang ditinggal saat haid harus qadha',
          relevantIds: {'art-009'},
        ),
        _NlpEvalCase(
          query: 'batas waktu darah nifas setelah melahirkan',
          relevantIds: {'art-010'},
        ),
        _NlpEvalCase(
          query: 'darah keluar kurang dari 24 jam darah fasad',
          relevantIds: {'art-011'},
        ),
        _NlpEvalCase(
          query: 'amalan yang boleh dan dilarang saat haid',
          relevantIds: {'art-012'},
        ),
        _NlpEvalCase(
          query: 'bolehkah zikir dan baca doa saat haid',
          relevantIds: {'art-012'},
        ),
        // 3 Kueri Tidak Relevan (Zero-Match Handling)
        _NlpEvalCase(
          query: 'resep kue bolu pandan kukus lembut',
          relevantIds: {},
          expectZeroMatch: true,
        ),
        _NlpEvalCase(
          query: 'harga tiket pesawat jakarta surabaya promo',
          relevantIds: {},
          expectZeroMatch: true,
        ),
        _NlpEvalCase(
          query: 'jadwal pertandingan sepak bola liga inggris',
          relevantIds: {},
          expectZeroMatch: true,
        ),
      ];

      final latenciesMs = <double>[];
      double sumPrecision = 0.0;
      double sumRecall = 0.0;
      double sumF1 = 0.0;
      int relevantQueryCount = 0;

      int totalTp = 0;
      int totalFp = 0;
      int totalFn = 0;
      int zeroMatchPassed = 0;
      int zeroMatchTotal = 0;
      int top1Hits = 0;

      // ignore: avoid_print
      print('\n================ HASIL UJI PERFORMA NLP (20 KUERI) ================');
      // ignore: avoid_print
      print('No | Query | Latency (ms) | Retrieved (Top-3) | Relevant | P | R | F1 | Status');

      for (int i = 0; i < testCases.length; i++) {
        final tc = testCases[i];
        final sw = Stopwatch()..start();
        final results = engine.search(tc.query, topK: 3, threshold: 0.01);
        sw.stop();

        final latencyMs = sw.elapsedMicroseconds / 1000.0;
        latenciesMs.add(latencyMs);

        final retrievedIds = results.map((a) => a.id).toSet();

        if (tc.expectZeroMatch) {
          zeroMatchTotal++;
          final isZeroMatch = retrievedIds.isEmpty;
          if (isZeroMatch) zeroMatchPassed++;
          totalFp += retrievedIds.length;

          // ignore: avoid_print
          print(
            '${i + 1} | "${tc.query}" | ${latencyMs.toStringAsFixed(3)} | '
            '${retrievedIds.isEmpty ? "-" : retrievedIds.join(",")} | - | - | - | - | '
            '${isZeroMatch ? "ZERO-MATCH OK" : "FALSE POSITIVE"}',
          );
        } else {
          relevantQueryCount++;
          if (results.isNotEmpty && tc.relevantIds.contains(results.first.id)) {
            top1Hits++;
          }
          final tp = retrievedIds.intersection(tc.relevantIds).length;
          final fp = retrievedIds.difference(tc.relevantIds).length;
          final fn = tc.relevantIds.difference(retrievedIds).length;

          totalTp += tp;
          totalFp += fp;
          totalFn += fn;

          final precision = retrievedIds.isEmpty ? 0.0 : tp / retrievedIds.length;
          final recall = tc.relevantIds.isEmpty ? 1.0 : tp / tc.relevantIds.length;
          final f1 = (precision + recall) == 0.0
              ? 0.0
              : (2 * precision * recall) / (precision + recall);

          sumPrecision += precision;
          sumRecall += recall;
          sumF1 += f1;

          // ignore: avoid_print
          print(
            '${i + 1} | "${tc.query}" | ${latencyMs.toStringAsFixed(3)} | '
            '${retrievedIds.join(",")} | ${tc.relevantIds.join(",")} | '
            '${precision.toStringAsFixed(2)} | ${recall.toStringAsFixed(2)} | ${f1.toStringAsFixed(2)} | '
            '${tp > 0 ? "MATCH" : "MISS"}',
          );
        }
      }

      final minLatency = latenciesMs.reduce((a, b) => a < b ? a : b);
      final maxLatency = latenciesMs.reduce((a, b) => a > b ? a : b);
      final avgLatency = latenciesMs.reduce((a, b) => a + b) / latenciesMs.length;

      final macroPrecision = sumPrecision / relevantQueryCount;
      final macroRecall = sumRecall / relevantQueryCount;
      final macroF1 = sumF1 / relevantQueryCount;

      final microPrecision = (totalTp + totalFp) == 0 ? 0.0 : totalTp / (totalTp + totalFp);
      final microRecall = (totalTp + totalFn) == 0 ? 0.0 : totalTp / (totalTp + totalFn);
      final microF1 = (microPrecision + microRecall) == 0.0
          ? 0.0
          : (2 * microPrecision * microRecall) / (microPrecision + microRecall);

      // ignore: avoid_print
      print('\n---------------- RINGKASAN LATENCY (ms) ----------------');
      // ignore: avoid_print
      print('Min Latency : ${minLatency.toStringAsFixed(3)} ms');
      // ignore: avoid_print
      print('Max Latency : ${maxLatency.toStringAsFixed(3)} ms');
      // ignore: avoid_print
      print('Avg Latency : ${avgLatency.toStringAsFixed(3)} ms');

      // ignore: avoid_print
      print('\n---------------- RINGKASAN AKURASI IR ----------------');
      // ignore: avoid_print
      print('Macro Precision (17 kueri relevan) : ${macroPrecision.toStringAsFixed(4)}');
      // ignore: avoid_print
      print('Macro Recall    (17 kueri relevan) : ${macroRecall.toStringAsFixed(4)}');
      // ignore: avoid_print
      print('Macro F1-Score  (17 kueri relevan) : ${macroF1.toStringAsFixed(4)}');
      // ignore: avoid_print
      print('Micro Precision (20 kueri total)   : ${microPrecision.toStringAsFixed(4)}');
      // ignore: avoid_print
      print('Micro Recall    (20 kueri total)   : ${microRecall.toStringAsFixed(4)}');
      // ignore: avoid_print
      print('Micro F1-Score  (20 kueri total)   : ${microF1.toStringAsFixed(4)}');
      // ignore: avoid_print
      print('Zero-Match Handling                : $zeroMatchPassed / $zeroMatchTotal');
      // ignore: avoid_print
      print('Top-1 Accuracy (Hit@1)             : $top1Hits / $relevantQueryCount (${((top1Hits / relevantQueryCount) * 100).toStringAsFixed(2)}%)');
      // ignore: avoid_print
      print('===================================================================\n');

      expect(zeroMatchPassed, zeroMatchTotal);
      expect(macroRecall, greaterThanOrEqualTo(0.80));
      expect(microF1, greaterThanOrEqualTo(0.45));
      expect(top1Hits / relevantQueryCount, greaterThanOrEqualTo(0.80));
    });
  });
}
