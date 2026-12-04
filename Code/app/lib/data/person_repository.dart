// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7). Chỉ `export ... show`: symbol đã
// dời sang Domain/Data canonical, provider đã dời sang
// app/dependency_injection (M4). Không khai báo gì ở đây. Không file nào trong
// lib/ được import file này.
export 'package:nepnha/app/dependency_injection/person_providers.dart'
    show PersonRepositoryProvider, personRepositoryProvider;
export 'package:nepnha/data/repositories/store_person_repository.dart'
    show InMemoryPersonRepository;
export 'package:nepnha/domain/repositories/person_repository.dart'
    show PersonRepository;
