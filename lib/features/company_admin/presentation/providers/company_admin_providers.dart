import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../../data/company_admin_repository.dart';

final companyAdminRepositoryProvider = Provider<CompanyAdminRepository>((ref) {
  return CompanyAdminRepository(ref.watch(dioProvider));
});

final companyAdminDashboardProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
      return ref.watch(companyAdminRepositoryProvider).getDashboard();
    });
