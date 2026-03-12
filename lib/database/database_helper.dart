import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('ulu_coffee.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return openDatabase(
      path,
      version: 6,
      onConfigure: _onConfigure,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE
      )
    ''');

    await db.execute('''
      CREATE TABLE menus (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        price INTEGER NOT NULL,
        category_id INTEGER NOT NULL,
        image TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories (id)
      )
    ''');

    await _createOrderTables(db);
    await _createSettingsTable(db);
    await _createUsersTable(db);

    await _seedInitialData(db);
    await _seedInitialSettings(db);
    await _seedDefaultUsers(db);
  }

  Future<void> _createOrderTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_number TEXT NOT NULL UNIQUE,
        total_amount INTEGER NOT NULL,
        total_item INTEGER NOT NULL,
        payment_method TEXT NOT NULL DEFAULT 'CASH',
        amount_paid INTEGER NOT NULL DEFAULT 0,
        change_amount INTEGER NOT NULL DEFAULT 0,
        cashier_name TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS order_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id INTEGER NOT NULL,
        menu_id INTEGER NOT NULL,
        menu_name TEXT NOT NULL,
        price INTEGER NOT NULL,
        qty INTEGER NOT NULL,
        subtotal INTEGER NOT NULL,
        FOREIGN KEY (order_id) REFERENCES orders (id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _createSettingsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        store_name TEXT NOT NULL,
        store_address TEXT NOT NULL,
        store_phone TEXT NOT NULL,
        receipt_footer TEXT NOT NULL,
        default_cashier_name TEXT NOT NULL,
        auto_print_receipt INTEGER NOT NULL DEFAULT 0,
        active_cashier_name TEXT NOT NULL DEFAULT '',
        active_user_id INTEGER,
        active_user_name TEXT NOT NULL DEFAULT '',
        active_user_role TEXT NOT NULL DEFAULT '',
        printer_name TEXT NOT NULL DEFAULT '',
        printer_mac TEXT NOT NULL DEFAULT '',
        printer_paper_size TEXT NOT NULL DEFAULT '58',
        updated_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createUsersTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        full_name TEXT NOT NULL,
        username TEXT NOT NULL UNIQUE,
        pin TEXT NOT NULL,
        role TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Map<String, dynamic> _defaultSettingsMap() {
    return {
      'id': 1,
      'store_name': 'ULU COFFE',
      'store_address': 'Alamat toko belum diisi',
      'store_phone': '-',
      'receipt_footer': 'Terima kasih sudah berbelanja di ULU COFFE',
      'default_cashier_name': 'Kasir',
      'auto_print_receipt': 0,
      'active_cashier_name': '',
      'active_user_id': null,
      'active_user_name': '',
      'active_user_role': '',
      'printer_name': '',
      'printer_mac': '',
      'printer_paper_size': '58',
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  Future<void> _seedInitialSettings(Database db) async {
    final result = await db.query(
      'app_settings',
      where: 'id = ?',
      whereArgs: [1],
      limit: 1,
    );

    if (result.isEmpty) {
      await db.insert('app_settings', _defaultSettingsMap());
    }
  }

  Future<void> _seedDefaultUsers(Database db) async {
    final users = [
      {
        'full_name': 'Administrator',
        'username': 'admin',
        'pin': '1234',
        'role': 'admin',
        'is_active': 1,
        'created_at': DateTime.now().toIso8601String(),
      },
      {
        'full_name': 'Kasir 1',
        'username': 'kasir1',
        'pin': '1234',
        'role': 'cashier',
        'is_active': 1,
        'created_at': DateTime.now().toIso8601String(),
      },
    ];

    for (final user in users) {
      await db.insert(
        'users',
        user,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createOrderTables(db);
    }

    if (oldVersion < 3) {
      await _addColumnIfNotExists(
        db,
        tableName: 'orders',
        columnName: 'payment_method',
        columnDefinition: "TEXT NOT NULL DEFAULT 'CASH'",
      );
      await _addColumnIfNotExists(
        db,
        tableName: 'orders',
        columnName: 'amount_paid',
        columnDefinition: 'INTEGER NOT NULL DEFAULT 0',
      );
      await _addColumnIfNotExists(
        db,
        tableName: 'orders',
        columnName: 'change_amount',
        columnDefinition: 'INTEGER NOT NULL DEFAULT 0',
      );
    }

    if (oldVersion < 4) {
      await _addColumnIfNotExists(
        db,
        tableName: 'orders',
        columnName: 'cashier_name',
        columnDefinition: "TEXT NOT NULL DEFAULT ''",
      );

      await _createSettingsTable(db);
      await _seedInitialSettings(db);
    }

    if (oldVersion < 5) {
      await _createUsersTable(db);

      await _addColumnIfNotExists(
        db,
        tableName: 'app_settings',
        columnName: 'active_user_id',
        columnDefinition: 'INTEGER',
      );
      await _addColumnIfNotExists(
        db,
        tableName: 'app_settings',
        columnName: 'active_user_name',
        columnDefinition: "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfNotExists(
        db,
        tableName: 'app_settings',
        columnName: 'active_user_role',
        columnDefinition: "TEXT NOT NULL DEFAULT ''",
      );

      await _seedDefaultUsers(db);

      final settings = await db.query(
        'app_settings',
        where: 'id = ?',
        whereArgs: [1],
        limit: 1,
      );

      if (settings.isNotEmpty) {
        final row = settings.first;
        final oldCashierName =
            row['active_cashier_name']?.toString().trim() ?? '';
        final activeUserName = row['active_user_name']?.toString().trim() ?? '';

        if (activeUserName.isEmpty && oldCashierName.isNotEmpty) {
          await db.update(
            'app_settings',
            {
              'active_user_name': oldCashierName,
              'active_user_role': 'cashier',
              'updated_at': DateTime.now().toIso8601String(),
            },
            where: 'id = ?',
            whereArgs: [1],
          );
        }
      }
    }

    if (oldVersion < 6) {
      await _addColumnIfNotExists(
        db,
        tableName: 'app_settings',
        columnName: 'printer_name',
        columnDefinition: "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfNotExists(
        db,
        tableName: 'app_settings',
        columnName: 'printer_mac',
        columnDefinition: "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfNotExists(
        db,
        tableName: 'app_settings',
        columnName: 'printer_paper_size',
        columnDefinition: "TEXT NOT NULL DEFAULT '58'",
      );
    }
  }

  Future<void> _addColumnIfNotExists(
    Database db, {
    required String tableName,
    required String columnName,
    required String columnDefinition,
  }) async {
    final columns = await db.rawQuery('PRAGMA table_info($tableName)');
    final exists = columns.any((column) => column['name'] == columnName);

    if (!exists) {
      await db.execute(
        'ALTER TABLE $tableName ADD COLUMN $columnName $columnDefinition',
      );
    }
  }

  Future<void> _seedInitialData(Database db) async {
    final categories = [
      'Coffee',
      'Non Coffee',
      'Mojito',
      'Others',
      'Food',
      'Snack',
    ];

    for (final category in categories) {
      await db.insert(
        'categories',
        {'name': category},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    final now = DateTime.now().toIso8601String();

    final menus = [
      {
        'name': 'Espresso',
        'price': 18000,
        'category_id': 1,
        'image': '',
        'is_active': 1,
        'created_at': now,
      },
      {
        'name': 'Cappuccino',
        'price': 25000,
        'category_id': 1,
        'image': '',
        'is_active': 1,
        'created_at': now,
      },
      {
        'name': 'Cafe Latte',
        'price': 27000,
        'category_id': 1,
        'image': '',
        'is_active': 1,
        'created_at': now,
      },
      {
        'name': 'Matcha Latte',
        'price': 28000,
        'category_id': 2,
        'image': '',
        'is_active': 1,
        'created_at': now,
      },
      {
        'name': 'Chocolate',
        'price': 26000,
        'category_id': 2,
        'image': '',
        'is_active': 1,
        'created_at': now,
      },
      {
        'name': 'Lemon Mojito',
        'price': 22000,
        'category_id': 3,
        'image': '',
        'is_active': 1,
        'created_at': now,
      },
      {
        'name': 'French Fries',
        'price': 20000,
        'category_id': 6,
        'image': '',
        'is_active': 1,
        'created_at': now,
      },
      {
        'name': 'Rice Bowl',
        'price': 30000,
        'category_id': 5,
        'image': '',
        'is_active': 1,
        'created_at': now,
      },
    ];

    for (final menu in menus) {
      await db.insert(
        'menus',
        menu,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  Future<List<Map<String, dynamic>>> getAllCategories() async {
    final db = await instance.database;
    return db.query('categories', orderBy: 'id ASC');
  }

  Future<List<Map<String, dynamic>>> getAllMenus() async {
    final db = await instance.database;
    return db.rawQuery('''
      SELECT 
        menus.id,
        menus.name,
        menus.price,
        menus.image,
        menus.is_active,
        menus.category_id,
        categories.name AS category_name
      FROM menus
      JOIN categories ON menus.category_id = categories.id
      ORDER BY menus.id DESC
    ''');
  }

  Future<List<Map<String, dynamic>>> getActiveMenus() async {
    final db = await instance.database;
    return db.rawQuery('''
      SELECT 
        menus.id,
        menus.name,
        menus.price,
        menus.image,
        menus.is_active,
        menus.category_id,
        categories.name AS category_name
      FROM menus
      JOIN categories ON menus.category_id = categories.id
      WHERE menus.is_active = 1
      ORDER BY categories.name ASC, menus.name ASC
    ''');
  }

  Future<int> insertCategory(String name) async {
    final db = await instance.database;
    return db.insert('categories', {'name': name.trim()});
  }

  Future<int> updateCategory(int id, String name) async {
    final db = await instance.database;
    return db.update(
      'categories',
      {'name': name.trim()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> countMenusByCategory(int categoryId) async {
    final db = await instance.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM menus WHERE category_id = ?',
      [categoryId],
    );
    return (result.first['total'] as num).toInt();
  }

  Future<int> deleteCategory(int id) async {
    final db = await instance.database;
    return db.delete(
      'categories',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> insertMenu({
    required String name,
    required int price,
    required int categoryId,
    String image = '',
  }) async {
    final db = await instance.database;
    return db.insert('menus', {
      'name': name.trim(),
      'price': price,
      'category_id': categoryId,
      'image': image,
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<int> updateMenu({
    required int id,
    required String name,
    required int price,
    required int categoryId,
    String image = '',
    int isActive = 1,
  }) async {
    final db = await instance.database;
    return db.update(
      'menus',
      {
        'name': name.trim(),
        'price': price,
        'category_id': categoryId,
        'image': image,
        'is_active': isActive,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteMenu(int id) async {
    final db = await instance.database;
    return db.delete(
      'menus',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<Map<String, dynamic>> getAppSettings() async {
    final db = await instance.database;
    final result = await db.query(
      'app_settings',
      where: 'id = ?',
      whereArgs: [1],
      limit: 1,
    );

    if (result.isNotEmpty) {
      return result.first;
    }

    final defaults = _defaultSettingsMap();
    await db.insert('app_settings', defaults);
    return defaults;
  }

  Future<void> saveAppSettings({
    required String storeName,
    required String storeAddress,
    required String storePhone,
    required String receiptFooter,
    required String defaultCashierName,
    required bool autoPrintReceipt,
    String? activeCashierName,
  }) async {
    final db = await instance.database;
    final current = await getAppSettings();

    await db.insert(
      'app_settings',
      {
        'id': 1,
        'store_name': storeName.trim(),
        'store_address': storeAddress.trim(),
        'store_phone': storePhone.trim(),
        'receipt_footer': receiptFooter.trim(),
        'default_cashier_name': defaultCashierName.trim(),
        'auto_print_receipt': autoPrintReceipt ? 1 : 0,
        'active_cashier_name':
            activeCashierName ?? current['active_cashier_name'].toString(),
        'active_user_id': current['active_user_id'],
        'active_user_name': current['active_user_name'].toString(),
        'active_user_role': current['active_user_role'].toString(),
        'printer_name': current['printer_name'].toString(),
        'printer_mac': current['printer_mac'].toString(),
        'printer_paper_size': current['printer_paper_size'].toString(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> savePrinterSettings({
    required String printerName,
    required String printerMac,
    required String paperSize,
  }) async {
    final db = await instance.database;
    final current = await getAppSettings();

    await db.insert(
      'app_settings',
      {
        'id': 1,
        'store_name': current['store_name'].toString(),
        'store_address': current['store_address'].toString(),
        'store_phone': current['store_phone'].toString(),
        'receipt_footer': current['receipt_footer'].toString(),
        'default_cashier_name': current['default_cashier_name'].toString(),
        'auto_print_receipt':
            (current['auto_print_receipt'] as num?)?.toInt() == 1 ? 1 : 0,
        'active_cashier_name': current['active_cashier_name'].toString(),
        'active_user_id': current['active_user_id'],
        'active_user_name': current['active_user_name'].toString(),
        'active_user_role': current['active_user_role'].toString(),
        'printer_name': printerName.trim(),
        'printer_mac': printerMac.trim(),
        'printer_paper_size': paperSize.trim(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clearPrinterSettings() async {
    final db = await instance.database;
    final current = await getAppSettings();

    await db.insert(
      'app_settings',
      {
        'id': 1,
        'store_name': current['store_name'].toString(),
        'store_address': current['store_address'].toString(),
        'store_phone': current['store_phone'].toString(),
        'receipt_footer': current['receipt_footer'].toString(),
        'default_cashier_name': current['default_cashier_name'].toString(),
        'auto_print_receipt':
            (current['auto_print_receipt'] as num?)?.toInt() == 1 ? 1 : 0,
        'active_cashier_name': current['active_cashier_name'].toString(),
        'active_user_id': current['active_user_id'],
        'active_user_name': current['active_user_name'].toString(),
        'active_user_role': current['active_user_role'].toString(),
        'printer_name': '',
        'printer_mac': '',
        'printer_paper_size': current['printer_paper_size'].toString().isEmpty
            ? '58'
            : current['printer_paper_size'].toString(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, dynamic>?> loginUser({
    required String username,
    required String pin,
  }) async {
    final db = await instance.database;
    final normalizedUsername = username.trim().toLowerCase();

    final result = await db.query(
      'users',
      where: 'LOWER(username) = ? AND pin = ? AND is_active = 1',
      whereArgs: [normalizedUsername, pin.trim()],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    final user = result.first;

    await saveActiveUserSession(
      userId: (user['id'] as num).toInt(),
      fullName: user['full_name'].toString(),
      role: user['role'].toString(),
    );

    return user;
  }

  Future<void> saveActiveUserSession({
    required int userId,
    required String fullName,
    required String role,
  }) async {
    final db = await instance.database;
    await getAppSettings();

    await db.update(
      'app_settings',
      {
        'active_user_id': userId,
        'active_user_name': fullName.trim(),
        'active_user_role': role.trim(),
        'active_cashier_name': fullName.trim(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [1],
    );
  }

  Future<void> clearActiveUserSession() async {
    final db = await instance.database;

    await db.update(
      'app_settings',
      {
        'active_user_id': null,
        'active_user_name': '',
        'active_user_role': '',
        'active_cashier_name': '',
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [1],
    );
  }

  Future<Map<String, dynamic>?> getActiveUserSession() async {
    final settings = await getAppSettings();
    final activeUserName =
        settings['active_user_name']?.toString().trim() ?? '';
    final activeUserRole =
        settings['active_user_role']?.toString().trim() ?? '';

    if (activeUserName.isEmpty || activeUserRole.isEmpty) {
      return null;
    }

    return {
      'id': settings['active_user_id'],
      'full_name': activeUserName,
      'role': activeUserRole,
    };
  }

  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final db = await instance.database;
    return db.query('users', orderBy: 'id DESC');
  }

  Future<List<Map<String, dynamic>>> getCashierUsers() async {
    final db = await instance.database;
    return db.query(
      'users',
      where: 'role = ?',
      whereArgs: ['cashier'],
      orderBy: 'is_active DESC, full_name ASC',
    );
  }

  Future<bool> isUsernameTaken(String username, {int? exceptUserId}) async {
    final db = await instance.database;
    final normalizedUsername = username.trim().toLowerCase();

    String where = 'LOWER(username) = ?';
    final List<Object?> whereArgs = [normalizedUsername];

    if (exceptUserId != null) {
      where += ' AND id != ?';
      whereArgs.add(exceptUserId);
    }

    final result = await db.query(
      'users',
      columns: ['id'],
      where: where,
      whereArgs: whereArgs,
      limit: 1,
    );

    return result.isNotEmpty;
  }

  Future<int> createUser({
    required String fullName,
    required String username,
    required String pin,
    required String role,
  }) async {
    final db = await instance.database;
    return db.insert('users', {
      'full_name': fullName.trim(),
      'username': username.trim().toLowerCase(),
      'pin': pin.trim(),
      'role': role.trim(),
      'is_active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<int> updateUser({
    required int userId,
    required String fullName,
    required String username,
    String? pin,
  }) async {
    final db = await instance.database;

    final data = <String, Object?>{
      'full_name': fullName.trim(),
      'username': username.trim().toLowerCase(),
    };

    if (pin != null && pin.trim().isNotEmpty) {
      data['pin'] = pin.trim();
    }

    return db.update(
      'users',
      data,
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<int> updateUserStatus({
    required int userId,
    required bool isActive,
  }) async {
    final db = await instance.database;
    return db.update(
      'users',
      {'is_active': isActive ? 1 : 0},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<int> createOrder({
    required String invoiceNumber,
    required int totalAmount,
    required int totalItem,
    required String paymentMethod,
    required int amountPaid,
    required int changeAmount,
    required String cashierName,
    required List<Map<String, dynamic>> items,
  }) async {
    final db = await instance.database;

    return db.transaction((txn) async {
      final orderId = await txn.insert('orders', {
        'invoice_number': invoiceNumber,
        'total_amount': totalAmount,
        'total_item': totalItem,
        'payment_method': paymentMethod,
        'amount_paid': amountPaid,
        'change_amount': changeAmount,
        'cashier_name': cashierName.trim(),
        'created_at': DateTime.now().toIso8601String(),
      });

      for (final item in items) {
        await txn.insert('order_items', {
          'order_id': orderId,
          'menu_id': item['menu_id'],
          'menu_name': item['menu_name'],
          'price': item['price'],
          'qty': item['qty'],
          'subtotal': item['subtotal'],
        });
      }

      return orderId;
    });
  }

  Future<List<Map<String, dynamic>>> getAllOrders() async {
    final db = await instance.database;
    return db.query('orders', orderBy: 'id DESC');
  }

  Future<Map<String, dynamic>?> getOrderById(int orderId) async {
    final db = await instance.database;
    final result = await db.query(
      'orders',
      where: 'id = ?',
      whereArgs: [orderId],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return result.first;
  }

  Future<List<Map<String, dynamic>>> getOrderItemsByOrderId(int orderId) async {
    final db = await instance.database;
    return db.query(
      'order_items',
      where: 'order_id = ?',
      whereArgs: [orderId],
      orderBy: 'id ASC',
    );
  }

  Future<void> setActiveCashierName(String cashierName) async {
    final db = await instance.database;
    await getAppSettings();

    await db.update(
      'app_settings',
      {
        'active_cashier_name': cashierName.trim(),
        'active_user_name': cashierName.trim(),
        'active_user_role': 'cashier',
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [1],
    );
  }

  Future<void> clearActiveCashierName() async {
    await clearActiveUserSession();
  }
}
