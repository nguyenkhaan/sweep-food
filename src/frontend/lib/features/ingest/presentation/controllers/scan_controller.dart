import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/ingest/data/repositories/scan_repository_impl.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_job.dart';
import 'package:sweepfood/features/ingest/domain/repositories/scan_repository.dart';

part 'scan_controller.g.dart';

/// Drives one capture → upload → extract cycle. The camera / voice screens
/// `read` this to run a scan and watch it for the in-flight state; the review
/// screens receive the resulting [ScanJob] via router `extra`.
@Riverpod(keepAlive: true)
class ScanController extends _$ScanController {
  @override
  Future<ScanJob?> build() async => null;

  Future<ScanJob> scanLabel(String imagePath) =>
      _run((r) => r.scanLabel(imagePath));

  Future<ScanJob> scanReceipt(String imagePath) =>
      _run((r) => r.scanReceipt(imagePath));

  Future<ScanJob> scanFridge(String imagePath) =>
      _run((r) => r.scanFridge(imagePath));

  Future<ScanJob> scanVoice({String? audioPath, String? transcript}) =>
      _run((r) => r.scanVoice(audioPath: audioPath, transcript: transcript));

  Future<ScanJob> lookupBarcode(String barcode) =>
      _run((r) => r.lookupBarcode(barcode));

  Future<ScanJob> _run(
    Future<Result<ScanJob>> Function(ScanRepository repo) call,
  ) async {
    state = const AsyncValue<ScanJob?>.loading();
    final result = await call(ref.read(scanRepositoryProvider));
    return result.fold(
      (failure) {
        if (ref.mounted) {
          state = AsyncValue<ScanJob?>.error(failure, StackTrace.current);
        }
        throw failure;
      },
      (job) {
        if (ref.mounted) {
          state = AsyncValue<ScanJob?>.data(job);
        }
        return job;
      },
    );
  }
}
