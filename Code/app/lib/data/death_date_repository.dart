// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7). Chỉ `export ... show`: symbol đã
// dời sang Domain/Data canonical, provider đã dời sang
// app/dependency_injection (M4). Không khai báo gì ở đây. Không file nào trong
// lib/ được import file này.
export 'package:nepnha/app/dependency_injection/death_date_providers.dart'
    show DeathDateRepositoryProvider, deathDateRepositoryProvider;
export 'package:nepnha/data/repositories/store_death_date_repository.dart'
    show InMemoryDeathDateRepository;
export 'package:nepnha/domain/repositories/death_date_repository.dart'
    show DeathDateRepository;
