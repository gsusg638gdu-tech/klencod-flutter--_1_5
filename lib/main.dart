// ============================================================
// Empire App — ملف واحد كامل
// ملاحظة AI: هذا محرك قواعد + شخصية + سياق (ليس LLM).
//            يعمل محلياً 100% بدون API خارجي.
//            لدمج LLM محلي لاحقاً: استبدل AiEngine.reply().
// ============================================================
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DB.instance.db;
  await Bootstrap.setupIfNeeded();
  runApp(const EmpireApp());
}

// ============================================================
// MODELS
// ============================================================
class Member {
  final int? id;
  final String name, rank, personality, status, avatarSeed;
  final int? teamId, regionId, joinedAt;
  final int stars, xp, level;
  final bool isBot, isLeader;
  final String? currentTask;

  const Member({
    this.id,
    required this.name,
    required this.rank,
    required this.personality,
    this.teamId,
    this.regionId,
    this.stars = 0,
    this.xp = 0,
    this.level = 1,
    this.status = 'active',
    this.isBot = true,
    this.isLeader = false,
    this.currentTask,
    this.joinedAt,
    required this.avatarSeed,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'rank': rank,
        'personality': personality,
        'team_id': teamId,
        'region_id': regionId,
        'stars': stars,
        'xp': xp,
        'level': level,
        'status': status,
        'is_bot': isBot ? 1 : 0,
        'is_leader': isLeader ? 1 : 0,
        'current_task': currentTask,
        'joined_at': joinedAt,
        'avatar_seed': avatarSeed,
      };

  factory Member.fromMap(Map<String, dynamic> m) => Member(
        id: m['id'] as int?,
        name: m['name'] as String,
        rank: m['rank'] as String,
        personality: m['personality'] as String,
        teamId: m['team_id'] as int?,
        regionId: m['region_id'] as int?,
        stars: (m['stars'] ?? 0) as int,
        xp: (m['xp'] ?? 0) as int,
        level: (m['level'] ?? 1) as int,
        status: (m['status'] ?? 'active') as String,
        isBot: ((m['is_bot'] ?? 1) as int) == 1,
        isLeader: ((m['is_leader'] ?? 0) as int) == 1,
        currentTask: m['current_task'] as String?,
        joinedAt: m['joined_at'] as int?,
        avatarSeed: (m['avatar_seed'] ?? '?') as String,
      );

  Member copyWith({
    int? id,
    String? name,
    String? rank,
    String? personality,
    int? teamId,
    int? regionId,
    int? stars,
    int? xp,
    int? level,
    String? status,
    bool? isBot,
    bool? isLeader,
    String? currentTask,
    int? joinedAt,
    String? avatarSeed,
  }) =>
      Member(
        id: id ?? this.id,
        name: name ?? this.name,
        rank: rank ?? this.rank,
        personality: personality ?? this.personality,
        teamId: teamId ?? this.teamId,
        regionId: regionId ?? this.regionId,
        stars: stars ?? this.stars,
        xp: xp ?? this.xp,
        level: level ?? this.level,
        status: status ?? this.status,
        isBot: isBot ?? this.isBot,
        isLeader: isLeader ?? this.isLeader,
        currentTask: currentTask ?? this.currentTask,
        joinedAt: joinedAt ?? this.joinedAt,
        avatarSeed: avatarSeed ?? this.avatarSeed,
      );

  static const List<String> ranks = [
    'عضو',
    'مشرف',
    'نائب رئيس فريق',
    'رئيس فريق',
    'نائب رئيس إقليم',
    'رئيس إقليم',
    'مستشار ثانٍ',
    'مستشار أول',
    'نائب إمبراطور',
    'إمبراطور',
  ];

  static const Map<String, int> rankReq = {
    'عضو': 0,
    'مشرف': 5,
    'نائب رئيس فريق': 15,
    'رئيس فريق': 35,
    'نائب رئيس إقليم': 60,
    'رئيس إقليم': 100,
    'مستشار ثانٍ': 150,
    'مستشار أول': 200,
    'نائب إمبراطور': 300,
  };

  int get rankIdx => ranks.indexOf(rank);
  String? get nextRank =>
      (rankIdx >= 0 && rankIdx < ranks.length - 1) ? ranks[rankIdx + 1] : null;
  bool get canPromote {
    final n = nextRank;
    if (n == null) return false;
    return stars >= (rankReq[n] ?? 999999);
  }
}

class Team {
  final int? id;
  final String name, emblem, description;
  final int color, createdAt;
  final int? regionId, captainId, viceCaptainId;
  final bool isOpen;

  const Team({
    this.id,
    required this.name,
    required this.emblem,
    required this.color,
    this.regionId,
    this.description = '',
    this.isOpen = true,
    this.captainId,
    this.viceCaptainId,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'emblem': emblem,
        'color': color,
        'region_id': regionId,
        'description': description,
        'is_open': isOpen ? 1 : 0,
        'captain_id': captainId,
        'vice_captain_id': viceCaptainId,
        'created_at': createdAt,
      };

  factory Team.fromMap(Map<String, dynamic> m) => Team(
        id: m['id'] as int?,
        name: m['name'] as String,
        emblem: m['emblem'] as String,
        color: m['color'] as int,
        regionId: m['region_id'] as int?,
        description: (m['description'] ?? '') as String,
        isOpen: ((m['is_open'] ?? 1) as int) == 1,
        captainId: m['captain_id'] as int?,
        viceCaptainId: m['vice_captain_id'] as int?,
        createdAt: m['created_at'] as int,
      );
}

class Region {
  final int? id;
  final String name;
  final int color, createdAt;
  final int? governorId, deputyId;
  const Region({
    this.id,
    required this.name,
    required this.color,
    this.governorId,
    this.deputyId,
    required this.createdAt,
  });
  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'color': color,
        'governor_id': governorId,
        'deputy_id': deputyId,
        'created_at': createdAt,
      };
  factory Region.fromMap(Map<String, dynamic> m) => Region(
        id: m['id'] as int?,
        name: m['name'] as String,
        color: m['color'] as int,
        governorId: m['governor_id'] as int?,
        deputyId: m['deputy_id'] as int?,
        createdAt: m['created_at'] as int,
      );
}

class Council {
  final int? id;
  final String name, kind;
  final int? regionId;
  final bool isQuiet;
  final int createdAt;
  const Council({
    this.id,
    required this.name,
    required this.kind,
    this.regionId,
    this.isQuiet = true,
    required this.createdAt,
  });
  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'kind': kind,
        'region_id': regionId,
        'is_quiet': isQuiet ? 1 : 0,
        'created_at': createdAt,
      };
  factory Council.fromMap(Map<String, dynamic> m) => Council(
        id: m['id'] as int?,
        name: m['name'] as String,
        kind: m['kind'] as String,
        regionId: m['region_id'] as int?,
        isQuiet: ((m['is_quiet'] ?? 1) as int) == 1,
        createdAt: m['created_at'] as int,
      );
}

class EmpireTask {
  final int? id;
  final String title, desc, forRank, status;
  final int? teamId, assignedTo, completedAt;
  final int createdAt;
  const EmpireTask({
    this.id,
    required this.title,
    required this.desc,
    required this.forRank,
    this.teamId,
    this.assignedTo,
    this.status = 'pending',
    required this.createdAt,
    this.completedAt,
  });
  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'title': title,
        'description': desc,
        'for_rank': forRank,
        'team_id': teamId,
        'assigned_to': assignedTo,
        'status': status,
        'created_at': createdAt,
        'completed_at': completedAt,
      };
  factory EmpireTask.fromMap(Map<String, dynamic> m) => EmpireTask(
        id: m['id'] as int?,
        title: m['title'] as String,
        desc: m['description'] as String,
        forRank: m['for_rank'] as String,
        teamId: m['team_id'] as int?,
        assignedTo: m['assigned_to'] as int?,
        status: (m['status'] ?? 'pending') as String,
        createdAt: m['created_at'] as int,
        completedAt: m['completed_at'] as int?,
      );
}

class Proposal {
  final int? id;
  final String title, body, source, status;
  final int createdAt;
  final int? decidedAt;
  const Proposal({
    this.id,
    required this.title,
    required this.body,
    required this.source,
    this.status = 'pending',
    required this.createdAt,
    this.decidedAt,
  });
  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'title': title,
        'body': body,
        'source_council': source,
        'status': status,
        'created_at': createdAt,
        'decided_at': decidedAt,
      };
  factory Proposal.fromMap(Map<String, dynamic> m) => Proposal(
        id: m['id'] as int?,
        title: m['title'] as String,
        body: m['body'] as String,
        source: m['source_council'] as String,
        status: (m['status'] ?? 'pending') as String,
        createdAt: m['created_at'] as int,
        decidedAt: m['decided_at'] as int?,
      );
}

class Law {
  final int? id;
  final String title, desc;
  final bool enabled;
  const Law({
    this.id,
    required this.title,
    required this.desc,
    required this.enabled,
  });
  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'title': title,
        'description': desc,
        'enabled': enabled ? 1 : 0,
      };
  factory Law.fromMap(Map<String, dynamic> m) => Law(
        id: m['id'] as int?,
        title: m['title'] as String,
        desc: m['description'] as String,
        enabled: ((m['enabled'] ?? 1) as int) == 1,
      );
}

class Tournament {
  final int? id;
  final String name, stage, status;
  final int createdAt;
  final String participantsJson, matchesJson;
  const Tournament({
    this.id,
    required this.name,
    this.stage = 'setup',
    this.status = 'setup',
    required this.createdAt,
    required this.participantsJson,
    required this.matchesJson,
  });
  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'stage': stage,
        'status': status,
        'created_at': createdAt,
        'participants_json': participantsJson,
        'matches_json': matchesJson,
      };
  factory Tournament.fromMap(Map<String, dynamic> m) => Tournament(
        id: m['id'] as int?,
        name: m['name'] as String,
        stage: (m['stage'] ?? 'setup') as String,
        status: (m['status'] ?? 'setup') as String,
        createdAt: m['created_at'] as int,
        participantsJson: (m['participants_json'] ?? '[]') as String,
        matchesJson: (m['matches_json'] ?? '[]') as String,
      );
  List<int> get participants =>
      (jsonDecode(participantsJson) as List).map((e) => e as int).toList();
  List<String> get matchLog =>
      (jsonDecode(matchesJson) as List).map((e) => e.toString()).toList();
}

class EmpireNotif {
  final int? id;
  final String type, title, body;
  final int createdAt;
  final bool read;
  const EmpireNotif({
    this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.read = false,
  });
  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'type': type,
        'title': title,
        'body': body,
        'created_at': createdAt,
        'read': read ? 1 : 0,
      };
  factory EmpireNotif.fromMap(Map<String, dynamic> m) => EmpireNotif(
        id: m['id'] as int?,
        type: m['type'] as String,
        title: m['title'] as String,
        body: m['body'] as String,
        createdAt: m['created_at'] as int,
        read: ((m['read'] ?? 0) as int) == 1,
      );
}

class ChatMsg {
  final int? id;
  final String roomId, senderName, senderRank, content, kind;
  final int? senderId;
  final int createdAt;
  const ChatMsg({
    this.id,
    required this.roomId,
    this.senderId,
    required this.senderName,
    required this.senderRank,
    required this.content,
    required this.createdAt,
    this.kind = 'bot',
  });
  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'room_id': roomId,
        'sender_id': senderId,
        'sender_name': senderName,
        'sender_rank': senderRank,
        'content': content,
        'created_at': createdAt,
        'kind': kind,
      };
  factory ChatMsg.fromMap(Map<String, dynamic> m) => ChatMsg(
        id: m['id'] as int?,
        roomId: m['room_id'] as String,
        senderId: m['sender_id'] as int?,
        senderName: m['sender_name'] as String,
        senderRank: m['sender_rank'] as String,
        content: m['content'] as String,
        createdAt: m['created_at'] as int,
        kind: (m['kind'] ?? 'bot') as String,
      );
}

// ============================================================
// DATABASE
// ============================================================
class DB {
  static final DB instance = DB._();
  DB._();
  Database? _db;
  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'empire.db');
    return openDatabase(path, version: 1, onCreate: _create);
  }

  Future<void> _create(Database d, int v) async {
    await d.execute('''CREATE TABLE members(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT UNIQUE NOT NULL,
      rank TEXT NOT NULL,
      personality TEXT NOT NULL,
      team_id INTEGER,
      region_id INTEGER,
      stars INTEGER DEFAULT 0,
      xp INTEGER DEFAULT 0,
      level INTEGER DEFAULT 1,
      status TEXT DEFAULT 'active',
      is_bot INTEGER DEFAULT 1,
      is_leader INTEGER DEFAULT 0,
      current_task TEXT,
      joined_at INTEGER,
      avatar_seed TEXT
    )''');
    await d.execute('''CREATE TABLE teams(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT UNIQUE NOT NULL,
      emblem TEXT NOT NULL,
      color INTEGER NOT NULL,
      region_id INTEGER,
      description TEXT DEFAULT '',
      is_open INTEGER DEFAULT 1,
      captain_id INTEGER,
      vice_captain_id INTEGER,
      created_at INTEGER NOT NULL
    )''');
    await d.execute('''CREATE TABLE regions(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT UNIQUE NOT NULL,
      color INTEGER NOT NULL,
      governor_id INTEGER,
      deputy_id INTEGER,
      created_at INTEGER NOT NULL
    )''');
    await d.execute('''CREATE TABLE councils(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      kind TEXT NOT NULL,
      region_id INTEGER,
      is_quiet INTEGER DEFAULT 1,
      created_at INTEGER NOT NULL
    )''');
    await d.execute('''CREATE TABLE tasks(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      description TEXT NOT NULL,
      for_rank TEXT NOT NULL,
      team_id INTEGER,
      assigned_to INTEGER,
      status TEXT DEFAULT 'pending',
      created_at INTEGER NOT NULL,
      completed_at INTEGER
    )''');
    await d.execute('''CREATE TABLE proposals(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      body TEXT NOT NULL,
      source_council TEXT NOT NULL,
      status TEXT DEFAULT 'pending',
      created_at INTEGER NOT NULL,
      decided_at INTEGER
    )''');
    await d.execute('''CREATE TABLE laws(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      description TEXT NOT NULL,
      enabled INTEGER DEFAULT 1
    )''');
    await d.execute('''CREATE TABLE tournaments(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      stage TEXT DEFAULT 'setup',
      status TEXT DEFAULT 'setup',
      created_at INTEGER NOT NULL,
      participants_json TEXT DEFAULT '[]',
      matches_json TEXT DEFAULT '[]'
    )''');
    await d.execute('''CREATE TABLE notifications(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      type TEXT NOT NULL,
      title TEXT NOT NULL,
      body TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      read INTEGER DEFAULT 0
    )''');
    await d.execute('''CREATE TABLE messages(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      room_id TEXT NOT NULL,
      sender_id INTEGER,
      sender_name TEXT NOT NULL,
      sender_rank TEXT NOT NULL,
      content TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      kind TEXT DEFAULT 'bot'
    )''');
    await d.execute('CREATE TABLE state(key TEXT PRIMARY KEY, value TEXT)');
    await d.execute('CREATE INDEX idx_msg ON messages(room_id, created_at)');
  }

  Future<int> insert(String t, Map<String, dynamic> row) async =>
      (await db).insert(t, row);

  Future<int> update(String t, Map<String, dynamic> row,
          {String? where, List<Object?>? args}) async =>
      (await db).update(t, row, where: where, whereArgs: args);

  Future<int> delete(String t, {String? where, List<Object?>? args}) async =>
      (await db).delete(t, where: where, whereArgs: args);

  Future<List<Map<String, dynamic>>> q(String t,
          {String? where,
          List<Object?>? args,
          String? orderBy,
          int? limit}) async =>
      (await db).query(t,
          where: where, whereArgs: args, orderBy: orderBy, limit: limit);

  Future<List<Member>> members() async =>
      (await q('members', orderBy: 'id')).map(Member.fromMap).toList();
  Future<List<Team>> teams() async =>
      (await q('teams', orderBy: 'id')).map(Team.fromMap).toList();
  Future<List<Region>> regions() async =>
      (await q('regions', orderBy: 'id')).map(Region.fromMap).toList();
  Future<List<Council>> councils() async =>
      (await q('councils', orderBy: 'id')).map(Council.fromMap).toList();
  Future<List<EmpireTask>> tasks() async =>
      (await q('tasks', orderBy: 'id')).map(EmpireTask.fromMap).toList();
  Future<List<Proposal>> proposals() async =>
      (await q('proposals', orderBy: 'created_at DESC'))
          .map(Proposal.fromMap)
          .toList();
  Future<List<Law>> laws() async =>
      (await q('laws', orderBy: 'id')).map(Law.fromMap).toList();
  Future<List<Tournament>> tournaments() async =>
      (await q('tournaments', orderBy: 'id DESC'))
          .map(Tournament.fromMap)
          .toList();
  Future<List<EmpireNotif>> notifs() async =>
      (await q('notifications', orderBy: 'created_at DESC', limit: 100))
          .map(EmpireNotif.fromMap)
          .toList();
  Future<List<ChatMsg>> msgs(String roomId, {int limit = 200}) async =>
      (await q('messages',
              where: 'room_id = ?',
              args: [roomId],
              orderBy: 'created_at ASC',
              limit: limit))
          .map(ChatMsg.fromMap)
          .toList();

  Future<String?> getState(String k) async {
    final r = await q('state', where: 'key = ?', args: [k]);
    return r.isEmpty ? null : r.first['value'] as String?;
  }

  Future<void> setState(String k, String v) async => (await db).insert(
      'state',
      {'key': k, 'value': v},
      conflictAlgorithm: ConflictAlgorithm.replace);
}

// ============================================================
// QUESTION BANK
// ============================================================
class Q {
  final String text;
  final List<String> opts;
  final int correct;
  const Q(this.text, this.opts, this.correct);
}

class QuestionBank {
  static const List<Q> _bank = [
    Q('ما عاصمة السعودية؟', ['الرياض', 'جدة', 'مكة', 'الدمام'], 0),
    Q('كم عدد أيام السنة الميلادية؟', ['365', '360', '366', '370'], 0),
    Q('أطول نهر في العالم؟', ['النيل', 'الأمازون', 'المسيسيبي', 'اليانغتسي'], 0),
    Q('مؤلف "مقدمة ابن خلدون"؟',
        ['ابن خلدون', 'ابن سينا', 'ابن رشد', 'الفارابي'], 0),
    Q('أكبر قارة في العالم؟', ['آسيا', 'أفريقيا', 'أوروبا', 'أمريكا'], 0),
    Q('الغاز الذي يحتاجه النبات للبناء الضوئي؟',
        ['ثاني أكسيد الكربون', 'الأكسجين', 'النيتروجين', 'الهيدروجين'], 0),
    Q('عدد كواكب المجموعة الشمسية؟', ['8', '9', '7', '10'], 0),
    Q('بداية الحرب العالمية الثانية؟', ['1939', '1945', '1914', '1920'], 0),
    Q('وحدة شدة التيار؟', ['أمبير', 'فولت', 'واط', 'أوم'], 0),
    Q('أول خليفة في الإسلام؟',
        ['أبو بكر الصديق', 'عمر بن الخطاب', 'عثمان بن عفان', 'علي بن أبي طالب'], 0),
    Q('أسرع حيوان بري؟', ['الفهد', 'الأسد', 'الحصان', 'الغزال'], 0),
    Q('أكثر عنصر وفرة في الغلاف الجوي؟',
        ['النيتروجين', 'الأكسجين', 'الأرجون', 'ثاني أكسيد الكربون'], 0),
    Q('عدد سور القرآن الكريم؟', ['114', '112', '116', '110'], 0),
    Q('عاصمة فرنسا؟', ['باريس', 'ليون', 'مرسيليا', 'نيس'], 0),
    Q('فائز كأس العالم 2022؟', ['الأرجنتين', 'فرنسا', 'البرازيل', 'ألمانيا'], 0),
    Q('البحر الذي يفصل أفريقيا عن أوروبا؟',
        ['المتوسط', 'الأحمر', 'العربي', 'الأطلسي'], 0),
    Q('عدد أضلاع المثلث؟', ['3', '4', '5', '6'], 0),
    Q('أصغر دولة في العالم؟',
        ['الفاتيكان', 'موناكو', 'مالطا', 'سنغافورة'], 0),
    Q('الوحدة الأساسية للحياة؟', ['الخلية', 'النسيج', 'العضو', 'الجهاز'], 0),
    Q('مكتشف قانون الجذب؟', ['نيوتن', 'أينشتاين', 'غاليليو', 'كبلر'], 0),
    Q('أعلى قمة جبلية في العالم؟',
        ['إيفرست', 'كليمنجارو', 'مونت بلانك', 'K2'], 0),
    Q('تأسيس السعودية الحديثة؟', ['1932', '1902', '1925', '1945'], 0),
    Q('عاصمة مصر؟', ['القاهرة', 'الإسكندرية', 'الجيزة', 'الأقصر'], 0),
    Q('عدد سكان الأرض تقريباً؟',
        ['8 مليار', '5 مليار', '10 مليار', '7 مليار'], 0),
    Q('مؤلف رواية "البؤساء"؟',
        ['فيكتور هوغو', 'ديكنز', 'تولستوي', 'دوستويفسكي'], 0),
  ];

  static final Random _rng = Random();
  static Q pick() {
    final q = _bank[_rng.nextInt(_bank.length)];
    final idx = List.generate(q.opts.length, (i) => i)..shuffle(_rng);
    return Q(q.text, idx.map((i) => q.opts[i]).toList(), idx.indexOf(q.correct));
  }

  static List<Q> batch(int n) {
    final out = <Q>[];
    final seen = <String>{};
    int guard = 0;
    while (out.length < n && guard < n * 6) {
      final q = pick();
      if (seen.add(q.text)) out.add(q);
      guard++;
    }
    return out;
  }
}

// ============================================================
// AI ENGINE — قواعد + شخصية + سياق (ليس LLM)
// ============================================================
class AiEngine {
  static final Random _rng = Random();

  static String reply(Member m, String userMsg, String ctx) {
    final msg = userMsg.trim();
    if (msg.isEmpty) return '${m.name}: ...';
    if (['سلام', 'مرحب', 'أهلا', 'اهلا'].any(msg.contains)) {
      return '${m.name}: وعليكم السلام يا إمبراطور، في خدمتك.';
    }
    if (['كيف', 'أخبارك', 'اخبارك'].any(msg.contains)) {
      return '${m.name}: بخير، جاهز لأوامرك.';
    }
    if (['نعم', 'موافق', 'أوافق', 'تم'].any(msg.contains)) {
      return '${m.name}: سمعاً وطاعة يا إمبراطور.';
    }
    if (['لا ', 'ارفض', 'مرفوض'].any(msg.contains)) {
      return '${m.name}: مفهوم، سأتوقف عن ذلك.';
    }
    if (['شكرا', 'أحسنت', 'احسنت'].any(msg.contains)) {
      return '${m.name}: هذا واجبي يا إمبراطور.';
    }
    switch (m.personality) {
      case 'حكيم':
        return '${m.name}: كلامك موزون يا إمبراطور، التخطيط الصبور هو الحل.';
      case 'متحمس':
        return '${m.name}: حماس! لننطلق يا إمبراطور! 🔥';
      case 'حذر':
        return '${m.name}: قبل التنفيذ يجب أن نزن العواقب جيداً.';
      case 'مخلص':
        return '${m.name}: الولاء لك، أمرك يُنفَّذ فوراً.';
      case 'متمرد':
        return '${m.name}: حسناً... لكن لي رأي آخر سأعلنه لاحقاً.';
      default:
        return '${m.name}: استلمت رسالتك يا إمبراطور.';
    }
  }

  static String qReaction(Member m, bool ok) {
    if (ok) {
      return [
        '${m.name}: إجابة صحيحة! ⭐',
        '${m.name}: أحسنت!',
        '${m.name}: بالضبط.',
        '${m.name}: ممتاز!'
      ][_rng.nextInt(4)];
    }
    return [
      '${m.name}: إجابة خاطئة.',
      '${m.name}: ليست صحيحة.',
      '${m.name}: خطأ، حاول مرة أخرى.',
      '${m.name}: للأسف.'
    ][_rng.nextInt(4)];
  }

  static Map<String, String> proposal() {
    final list = [
      ['تعزيز التجنيد', 'زيادة الأعضاء الجدد بنسبة 20% خلال الأسبوع القادم.'],
      ['فتح إقليم جديد', 'فتح إقليم جديد لدعم التوسع وزيادة عدد الفرق.'],
      ['حملة تدريب', 'إطلاق حملة تدريب للأعضاء الجدد على مهام الرتب.'],
      ['تعديل نظام النجوم', 'زيادة نجوم المهام الصعبة لتحفيز الأعضاء.'],
      ['مراجعة القوانين', 'إعادة النظر في قانون منع الإعلانات دون إذن.'],
      ['فريق نخبة', 'تكوين فريق نخبة من أفضل أعضاء الإمبراطورية.'],
      ['بطولة سريعة', 'إقامة بطولة سريعة بين الفرق النشطة.'],
      ['توسيع المجالس', 'إضافة أعضاء جدد لمجلس الشيوخ.'],
      ['مكافآت القادة', 'منح نجوم إضافية لقادة الفرق النشطة.'],
      ['ترقية استثنائية', 'ترقية عضو متميز استثناءً من شروط النجوم.'],
    ];
    final x = list[_rng.nextInt(list.length)];
    return {'title': x[0], 'body': x[1]};
  }
}

// ============================================================
// BOOTSTRAP
// ============================================================
class Bootstrap {
  static Future<void> setupIfNeeded() async {
    final db = DB.instance;
    final existing = await db.members();
    if (existing.isNotEmpty) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final rng = Random();

    // الإمبراطور (المستخدم)
    await db.insert(
        'members',
        Member(
          name: 'الإمبراطور',
          rank: 'إمبراطور',
          personality: 'حكيم',
          stars: 1000,
          xp: 1000,
          level: 10,
          isBot: false,
          isLeader: true,
          status: 'active',
          joinedAt: now,
          avatarSeed: 'E',
        ).toMap());

    // إقليم واحد
    final regionId = await db.insert(
        'regions',
        Region(
          name: 'القلب',
          color: 0xFF1E3A8A,
          createdAt: now,
        ).toMap());

    // فريقان
    final t1 = await db.insert(
        'teams',
        Team(
          name: 'الفرسان',
          emblem: 'ف',
          color: 0xFF1E40AF,
          regionId: regionId,
          description: 'فريق الفرسان',
          createdAt: now,
        ).toMap());
    final t2 = await db.insert(
        'teams',
        Team(
          name: 'الصقور',
          emblem: 'ص',
          color: 0xFF047857,
          regionId: regionId,
          description: 'فريق الصقور',
          createdAt: now,
        ).toMap());

    // المجالس الثلاثة
    for (final c in [
      ['مجلس النواب', 'parliament'],
      ['المجلس الأعلى', 'supreme'],
      ['مجلس الشيوخ', 'senate'],
    ]) {
      await db.insert(
          'councils',
          Council(name: c[0], kind: c[1], createdAt: now).toMap());
    }

    // القوانين السبعة
    for (final l in [
      ['احترام المسؤولين والقادة', 'يُمنع الإساءة للقادة أو تجاهل أوامرهم.'],
      ['احترام جميع الأعضاء', 'التعامل باحترام بين جميع الأعضاء دون استثناء.'],
      ['منع التخريب وإثارة الفوضى', 'أي محاولة لتخريب النظام تُعاقب بالطرد.'],
      ['منع الغش في الأسئلة والمسابقات', 'الغش يؤدي لإلغاء النتائج.'],
      ['الالتزام بمهام الرتبة', 'كل عضو ملتزم بمهام رتبته.'],
      ['منع الإعلانات دون إذن', 'الإعلانات تحتاج موافقة القيادة.'],
      ['منع سرقة الأعضاء ومحاولات تفكيك الفرق',
          'محاولات سحب الأعضاء تُعاقب.'],
    ]) {
      await db.insert(
          'laws', Law(title: l[0], desc: l[1], enabled: true).toMap());
    }

    // بوتات
    const names = [
      'أبو بكر', 'عمر', 'عثمان', 'علي', 'خالد', 'سعد', 'طلحة', 'الزبير',
      'حمزة', 'سلمان', 'بلال', 'معاذ', 'زيد', 'أنس', 'عمار', 'صهيب',
      'عبد الله', 'مصعب', 'طلال', 'فيصل', 'نواف', 'بندر', 'سلطان', 'فهد',
      'تركي', 'ماجد', 'وليد', 'ياسر', 'باسل', 'راشد', 'سعود', 'منصور',
      'عادل', 'سامي', 'جابر', 'مروان', 'نبيل'
    ];
    const personalities = ['حكيم', 'متحمس', 'حذر', 'مخلص', 'متمرد'];
    int ni = 0;
    String nxt() => names[(ni++) % names.length];

    // نائب + مستشاران
    for (final r in [
      ['نائب إمبراطور', 400, 8],
      ['مستشار أول', 250, 7],
      ['مستشار ثانٍ', 200, 6],
    ]) {
      final name = nxt();
      await db.insert(
          'members',
          Member(
            name: name,
            rank: r[0] as String,
            personality: personalities[rng.nextInt(personalities.length)],
            stars: r[1] as int,
            xp: (r[1] as int) * 5,
            level: r[2] as int,
            isBot: true,
            isLeader: true,
            joinedAt: now,
            avatarSeed: name.substring(0, 1),
          ).toMap());
    }

    // لكل فريق
    for (final tid in [t1, t2]) {
      final setup = [
        ['رئيس فريق', 100, true],
        ['نائب رئيس فريق', 60, false],
        ['مشرف', 20, false],
        ['عضو', 3, false],
        ['عضو', 2, false],
        ['عضو', 2, false],
        ['عضو', 1, false],
        ['عضو', 0, false],
      ];
      for (final s in setup) {
        final name = nxt();
        await db.insert(
            'members',
            Member(
              name: name,
              rank: s[0] as String,
              personality: personalities[rng.nextInt(personalities.length)],
              teamId: tid,
              regionId: regionId,
              stars: s[1] as int,
              xp: (s[1] as int) * 10,
              level: 1 + (s[1] as int) ~/ 20,
              isBot: true,
              isLeader: s[2] as bool,
              joinedAt: now,
              avatarSeed: name.substring(0, 1),
            ).toMap());
      }
    }

    // رسالة ترحيب
    await db.insert(
        'messages',
        ChatMsg(
          roomId: 'global',
          senderName: 'النظام',
          senderRank: 'نظام',
          content: 'مرحباً بك يا إمبراطور! إمبراطوريتك جاهزة.\n'
              'لديك فريقان وإقليم واحد وثلاثة مجالس.\n'
              'استخدم "الحضور" في أي غرفة لتشغيل البوتات.',
          createdAt: now,
          kind: 'system',
        ).toMap());
  }
}

// ============================================================
// WORLD ENGINE
// ============================================================
class WorldEngine {
  static final WorldEngine instance = WorldEngine._();
  WorldEngine._();

  Timer? _timer;
  bool _running = false;
  bool _tickBusy = false;
  int _ticks = 0;
  final Random _rng = Random();
  final Set<String> _attendance = {};

  final List<Future<void> Function()> _queue = [];
  bool _processing = false;

  static const int _quizEvery = 15; // 3 دقائق للاختبار، 150 للإنتاج
  static const int _expandEvery = 5;
  static const int _proposeEvery = 10;
  static const int _sabotageEvery = 30;

  bool get isRunning => _running;
  Set<String> get attendance => Set.unmodifiable(_attendance);

  Future<void> start() async {
    if (_running) return;
    _running = true;
    await DB.instance.setState('engine', '1');
    _timer = Timer.periodic(
        const Duration(seconds: 12), (_) => _tick());
  }

  Future<void> stop() async {
    _running = false;
    _timer?.cancel();
    _timer = null;
    await DB.instance.setState('engine', '0');
  }

  void setAttendance(String roomId, bool on) {
    if (on) {
      _attendance.add(roomId);
    } else {
      _attendance.remove(roomId);
    }
  }

  Future<void> enqueueAi(Future<void> Function() task) async {
    _queue.add(task);
    if (!_processing) await _drain();
  }

  Future<void> _drain() async {
    _processing = true;
    while (_queue.isNotEmpty) {
      final t = _queue.removeAt(0);
      try {
        await t();
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    _processing = false;
  }

  Future<void> _tick() async {
    if (!_running || _tickBusy) return;
    _tickBusy = true;
    _ticks++;
    try {
      if (_ticks % _expandEvery == 0) await _autoExpand();
      if (_ticks % _proposeEvery == 0) await _councilsPropose();
      if (_ticks % _quizEvery == 0) await _teamQuiz();
      if (_ticks % _sabotageEvery == 0) await _maybeSabotage();
    } catch (_) {}
    _tickBusy = false;
  }

  Future<void> _autoExpand() async {
    final db = DB.instance;
    if (await db.getState('recruiting') == '0') return;
    final members = await db.members();
    final teams = await db.teams();
    if (teams.isEmpty) return;
    final team = teams[_rng.nextInt(teams.length)];

    final pool = [
      'أبو بكر', 'عمر', 'عثمان', 'علي', 'خالد', 'سعد', 'طلحة', 'الزبير',
      'حمزة', 'سلمان', 'بلال', 'معاذ', 'زيد', 'أنس', 'عمار', 'صهيب',
      'عبد الله', 'مصعب', 'طلال', 'فيصل', 'نواف', 'بندر', 'سلطان', 'فهد',
      'تركي', 'ماجد', 'وليد', 'ياسر', 'باسل', 'راشد', 'سعود', 'منصور',
      'عادل', 'سامي', 'جابر', 'مروان', 'نبيل', 'حسن', 'حسين', 'كريم',
      'طارق', 'زياد', 'رامي', 'هاني', 'إياد', 'فراس', 'أيمن', 'معتز',
    ];
    final used = members.map((m) => m.name).toSet();
    final avail = pool.where((n) => !used.contains(n)).toList();
    if (avail.isEmpty) return;
    final name = avail[_rng.nextInt(avail.length)];

    await db.insert(
        'members',
        Member(
          name: name,
          rank: 'عضو',
          personality: ['حكيم', 'متحمس', 'حذر', 'مخلص', 'متمرد'][_rng.nextInt(5)],
          teamId: team.id,
          regionId: team.regionId,
          stars: _rng.nextInt(5),
          xp: _rng.nextInt(30),
          level: 1,
          isBot: true,
          joinedAt: DateTime.now().millisecondsSinceEpoch,
          avatarSeed: name.substring(0, 1),
        ).toMap());
    await _notify('join', 'عضو جديد', '$name انضم إلى فريق ${team.name}');

    // فريق جديد
    if (members.length >= teams.length * 12) {
      const pool2 = [
        ('الأسود', 'أ', 0xFFB91C1C),
        ('النسور', 'ن', 0xFF7C3AED),
        ('الذئاب', 'ذ', 0xFF0F766E),
        ('الصواعق', 'ق', 0xFFBE185D),
        ('العقارب', 'ع', 0xFFA16207),
      ];
      final used2 = teams.map((t) => t.name).toSet();
      final nxt = pool2.where((x) => !used2.contains(x.$1)).toList();
      if (nxt.isNotEmpty) {
        final regions = await db.regions();
        await db.insert(
            'teams',
            Team(
              name: nxt.first.$1,
              emblem: nxt.first.$2,
              color: nxt.first.$3,
              regionId: regions.isEmpty
                  ? null
                  : regions[_rng.nextInt(regions.length)].id,
              createdAt: DateTime.now().millisecondsSinceEpoch,
            ).toMap());
        await _notify('event', 'فريق جديد', 'تم فتح فريق ${nxt.first.$1}');
      }
    }

    // إقليم جديد
    final regions = await db.regions();
    if (members.length >= regions.length * 30 && regions.isNotEmpty) {
      const pool3 = [
        ('الشمال', 0xFF1E3A8A),
        ('الجنوب', 0xFF065F46),
        ('الشرق', 0xFF92400E),
        ('الغرب', 0xFF7F1D1D),
      ];
      final used3 = regions.map((r) => r.name).toSet();
      final nxt = pool3.where((x) => !used3.contains(x.$1)).toList();
      if (nxt.isNotEmpty) {
        await db.insert(
            'regions',
            Region(
              name: nxt.first.$1,
              color: nxt.first.$2,
              createdAt: DateTime.now().millisecondsSinceEpoch,
            ).toMap());
        await _notify('event', 'إقليم جديد', 'تم فتح إقليم ${nxt.first.$1}');
      }
    }
  }

  Future<void> _councilsPropose() async {
    final db = DB.instance;
    final councils = await db.councils();
    if (councils.isEmpty) return;
    final pend = await db.proposals();
    if (pend.where((p) => p.status == 'pending').length >= 3) return;
    if (_rng.nextInt(3) != 0) return;

    final council = councils[_rng.nextInt(councils.length)];
    final data = AiEngine.proposal();
    await db.insert(
        'proposals',
        Proposal(
          title: data['title']!,
          body: data['body']!,
          source: council.kind,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ).toMap());
    await _notify('proposal', 'اقتراح من ${council.name}',
        '${data['title']}: ${data['body']}');
  }

  Future<void> _teamQuiz() async {
    final db = DB.instance;
    final teams = await db.teams();
    if (teams.isEmpty) return;
    final team = teams[_rng.nextInt(teams.length)];
    final members = (await db.members())
        .where((m) => m.teamId == team.id && m.status == 'active')
        .toList();
    if (members.length < 2) return;

    final officials = members.where((m) => m.isLeader).toList();
    if (officials.isEmpty) officials.add(members.first);

    final qs = QuestionBank.batch(10);
    final room = 'team:${team.id}';
    int correctTotal = 0;
    final perf = <int, int>{};

    await db.insert(
        'messages',
        ChatMsg(
          roomId: room,
          senderName: 'النظام',
          senderRank: 'نظام',
          content: '📣 فعالية الأسئلة — فريق ${team.name} (10 أسئلة)',
          createdAt: DateTime.now().millisecondsSinceEpoch,
          kind: 'system',
        ).toMap());

    for (int i = 0; i < qs.length; i++) {
      final q = qs[i];
      final asker = officials[i % officials.length];

      await db.insert(
          'messages',
          ChatMsg(
            roomId: room,
            senderId: asker.id,
            senderName: asker.name,
            senderRank: asker.rank,
            content:
                'سؤال ${i + 1}: ${q.text}\n${q.opts.map((o) => '• $o').join('\n')}',
            createdAt: DateTime.now().millisecondsSinceEpoch,
            kind: 'question',
          ).toMap());
      await Future<void>.delayed(const Duration(milliseconds: 300));

      final answerers =
          (List<Member>.from(members)..shuffle(_rng)).take(2).toList();
      for (final a in answerers) {
        final chance = ((a.stars + 5) / 40.0).clamp(0.15, 0.95);
        final correct = _rng.nextDouble() < chance;
        final ans = correct
            ? q.opts[q.correct]
            : q.opts[(q.correct + 1 + _rng.nextInt(q.opts.length - 1)) %
                q.opts.length];

        await db.insert(
            'messages',
            ChatMsg(
              roomId: room,
              senderId: a.id,
              senderName: a.name,
              senderRank: a.rank,
              content: '${a.name}: $ans',
              createdAt: DateTime.now().millisecondsSinceEpoch,
              kind: 'bot',
            ).toMap());
        await Future<void>.delayed(const Duration(milliseconds: 200));

        await db.insert(
            'messages',
            ChatMsg(
              roomId: room,
              senderId: asker.id,
              senderName: asker.name,
              senderRank: asker.rank,
              content: AiEngine.qReaction(a, correct),
              createdAt: DateTime.now().millisecondsSinceEpoch,
              kind: 'bot',
            ).toMap());
        await Future<void>.delayed(const Duration(milliseconds: 200));

        if (correct) {
          correctTotal++;
          perf[a.id!] = (perf[a.id!] ?? 0) + 1;
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }

    final top = perf.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (int i = 0; i < top.take(3).length; i++) {
      final found =
          members.where((x) => x.id == top[i].key).toList();
      if (found.isEmpty) continue;
      final m = found.first;
      final bonus = [3, 2, 1][i];
      await db.update(
          'members',
          m
              .copyWith(stars: m.stars + bonus, xp: m.xp + bonus * 10)
              .toMap(),
          where: 'id = ?',
          args: [m.id]);
    }
    await db.insert(
        'messages',
        ChatMsg(
          roomId: room,
          senderName: 'النظام',
          senderRank: 'نظام',
          content: '✅ انتهت الفعالية — إجابات صحيحة إجمالاً: $correctTotal',
          createdAt: DateTime.now().millisecondsSinceEpoch,
          kind: 'system',
        ).toMap());
    await _notify('event', 'فعالية أسئلة',
        '${team.name} — $correctTotal إجابة صحيحة');
  }

  Future<void> _maybeSabotage() async {
    if (_rng.nextInt(3) != 0) return;
    final db = DB.instance;
    final teams = await db.teams();
    if (teams.isEmpty) return;
    final team = teams[_rng.nextInt(teams.length)];
    final members = (await db.members())
        .where((m) => m.teamId == team.id && m.rank == 'عضو')
        .toList();
    if (members.isEmpty) return;
    final suspect = members[_rng.nextInt(members.length)];

    await db.insert(
        'messages',
        ChatMsg(
          roomId: 'team:${team.id}',
          senderName: 'الإدارة',
          senderRank: 'إدارة',
          content: '🚨 تم رصد مخالفة من ${suspect.name} — قيد المراجعة',
          createdAt: DateTime.now().millisecondsSinceEpoch,
          kind: 'system',
        ).toMap());
    await _notify(
        'violation', 'مخالفة محتملة', '${suspect.name} في ${team.name}');
  }

  Future<void> _notify(String type, String title, String body) async {
    await DB.instance.insert(
        'notifications',
        EmpireNotif(
          type: type,
          title: title,
          body: body,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ).toMap());
  }
}

// ============================================================
// APP STATE
// ============================================================
class AppState extends ChangeNotifier {
  final db = DB.instance;
  final engine = WorldEngine.instance;
  final Random _rng = Random();

  List<Member> members = [];
  List<Team> teams = [];
  List<Region> regions = [];
  List<Council> councils = [];
  List<EmpireTask> tasks = [];
  List<Proposal> proposals = [];
  List<Law> laws = [];
  List<Tournament> tournaments = [];
  List<EmpireNotif> notifs = [];

  bool _initDone = false;
  bool get initDone => _initDone;
  bool worldOn = true;
  bool recruiting = true;

  Member get emperor {
    if (members.isEmpty) {
      return const Member(
          name: 'الإمبراطور',
          rank: 'إمبراطور',
          personality: 'حكيم',
          avatarSeed: 'E',
          isBot: false,
          isLeader: true);
    }
    return members.firstWhere((m) => m.rank == 'إمبراطور',
        orElse: () => members.first);
  }

  Future<void> init() async {
    try {
      await reload();
      final s = await db.getState('engine');
      worldOn = s != '0';
      final rec = await db.getState('recruiting');
      recruiting = rec != '0';
      if (worldOn) await engine.start();
    } catch (e) {
      // log
    } finally {
      _initDone = true;
      notifyListeners();
    }
  }

  Future<void> reload() async {
    members = await db.members();
    teams = await db.teams();
    regions = await db.regions();
    councils = await db.councils();
    tasks = await db.tasks();
    proposals = await db.proposals();
    laws = await db.laws();
    tournaments = await db.tournaments();
    notifs = await db.notifs();
    notifyListeners();
  }

  Future<void> toggleWorld(bool v) async {
    worldOn = v;
    if (v) {
      await engine.start();
    } else {
      await engine.stop();
    }
    notifyListeners();
  }

  Future<void> toggleRecruiting(bool v) async {
    recruiting = v;
    await db.setState('recruiting', v ? '1' : '0');
    notifyListeners();
  }

  Member? find(int id) {
    final m = members.where((x) => x.id == id).toList();
    return m.isEmpty ? null : m.first;
  }

  Team? findTeam(int id) {
    final t = teams.where((x) => x.id == id).toList();
    return t.isEmpty ? null : t.first;
  }

  Region? findRegion(int id) {
    final r = regions.where((x) => x.id == id).toList();
    return r.isEmpty ? null : r.first;
  }

  Future<void> promote(int id) async {
    final m = find(id);
    if (m == null) return;
    final n = m.nextRank;
    if (n == null || !m.canPromote) return;
    await db.update(
        'members', m.copyWith(rank: n, isLeader: true).toMap(),
        where: 'id = ?', args: [id]);
    await _notify('promotion', 'ترقية', '${m.name} → $n');
    await reload();
  }

  Future<void> demote(int id) async {
    final m = find(id);
    if (m == null) return;
    final i = m.rankIdx;
    if (i <= 0) return;
    final prev = Member.ranks[i - 1];
    await db.update('members', m.copyWith(rank: prev).toMap(),
        where: 'id = ?', args: [id]);
    await _notify('promotion', 'تنزيل رتبة', '${m.name} → $prev');
    await reload();
  }

  Future<void> kick(int id, String by) async {
    final m = find(id);
    if (m == null || m.rank == 'إمبراطور') return;
    await db.delete('members', where: 'id = ?', args: [id]);
    await _notify('kick', 'طرد', '${m.name} — بواسطة $by');
    await reload();
  }

  Future<void> setStatus(int id, String s) async {
    final m = find(id);
    if (m == null) return;
    await db.update('members', m.copyWith(status: s).toMap(),
        where: 'id = ?', args: [id]);
    await reload();
  }

  Future<void> addStars(int id, int n) async {
    final m = find(id);
    if (m == null) return;
    await db.update(
        'members', m.copyWith(stars: m.stars + n, xp: m.xp + n * 10).toMap(),
        where: 'id = ?', args: [id]);
    await reload();
  }

  Future<void> assignTask(int id, String title) async {
    final m = find(id);
    if (m == null) return;
    await db.update('members', m.copyWith(currentTask: title).toMap(),
        where: 'id = ?', args: [id]);
    await db.insert(
        'tasks',
        EmpireTask(
          title: title,
          desc: 'مهمة يدوية',
          forRank: m.rank,
          teamId: m.teamId,
          assignedTo: id,
          status: 'in_progress',
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ).toMap());
    await reload();
  }

  Future<void> completeTask(int id) async {
    final t = tasks.where((x) => x.id == id).toList();
    if (t.isEmpty) return;
    final task = t.first;
    await db.update(
        'tasks',
        EmpireTask(
          id: task.id,
          title: task.title,
          desc: task.desc,
          forRank: task.forRank,
          teamId: task.teamId,
          assignedTo: task.assignedTo,
          status: 'done',
          createdAt: task.createdAt,
          completedAt: DateTime.now().millisecondsSinceEpoch,
        ).toMap(),
        where: 'id = ?',
        args: [id]);
    if (task.assignedTo != null) {
      final m = find(task.assignedTo!);
      if (m != null) {
        await db.update('members',
            m.copyWith(currentTask: null, stars: m.stars + 1, xp: m.xp + 10).toMap(),
            where: 'id = ?',
            args: [m.id]);
      }
    }
    await reload();
  }

  Future<void> deleteTask(int id) async {
    await db.delete('tasks', where: 'id = ?', args: [id]);
    await reload();
  }

  Future<void> toggleLaw(Law l) async {
    await db.update(
        'laws',
        Law(id: l.id, title: l.title, desc: l.desc, enabled: !l.enabled)
            .toMap(),
        where: 'id = ?',
        args: [l.id]);
    await reload();
  }

  Future<void> decideProposal(int id, bool ok) async {
    final list = proposals.where((x) => x.id == id).toList();
    if (list.isEmpty) return;
    final p = list.first;
    await db.update(
        'proposals',
        Proposal(
          id: p.id,
          title: p.title,
          body: p.body,
          source: p.source,
          status: ok ? 'approved' : 'rejected',
          createdAt: p.createdAt,
          decidedAt: DateTime.now().millisecondsSinceEpoch,
        ).toMap(),
        where: 'id = ?',
        args: [id]);
    await _notify('proposal', ok ? 'تمت الموافقة' : 'تم الرفض', p.title);
    await reload();
  }

  Future<void> closeTeam(int id, String by) async {
    final t = findTeam(id);
    if (t == null) return;
    await db.update(
        'teams',
        Team(
          id: t.id,
          name: t.name,
          emblem: t.emblem,
          color: t.color,
          regionId: t.regionId,
          description: t.description,
          isOpen: false,
          captainId: t.captainId,
          viceCaptainId: t.viceCaptainId,
          createdAt: t.createdAt,
        ).toMap(),
        where: 'id = ?',
        args: [id]);
    await _notify('event', 'إغلاق فريق', '${t.name} — بواسطة $by');
    await reload();
  }

  Future<void> reopenTeam(int id) async {
    final t = findTeam(id);
    if (t == null) return;
    await db.update(
        'teams',
        Team(
          id: t.id,
          name: t.name,
          emblem: t.emblem,
          color: t.color,
          regionId: t.regionId,
          description: t.description,
          isOpen: true,
          captainId: t.captainId,
          viceCaptainId: t.viceCaptainId,
          createdAt: t.createdAt,
        ).toMap(),
        where: 'id = ?',
        args: [id]);
    await reload();
  }

  Future<void> createTournament(String name, List<int> teamIds) async {
    await db.insert(
        'tournaments',
        Tournament(
          name: name,
          participantsJson: jsonEncode(teamIds),
          matchesJson: jsonEncode([]),
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ).toMap());
    await reload();
  }

  Future<void> runTournament(int tid) async {
    final list = tournaments.where((x) => x.id == tid).toList();
    if (list.isEmpty) return;
    final t = list.first;
    if (t.status == 'done') return;
    List<int> current = List<int>.from(t.participants);
    if (current.length < 2 || current.length.isOdd) return;

    final results = <String>[];
    await db.insert(
        'messages',
        ChatMsg(
          roomId: 'tournament',
          senderName: 'النظام',
          senderRank: 'نظام',
          content: '🏆 بدء بطولة: ${t.name} (${current.length} فريق)',
          createdAt: DateTime.now().millisecondsSinceEpoch,
          kind: 'system',
        ).toMap());

    while (current.length > 1) {
      final stage = _stageName(current.length);
      final next = <int>[];
      for (int i = 0; i < current.length; i += 2) {
        final homeId = current[i];
        final awayId = current[i + 1];
        final res = await _playMatch(homeId, awayId);
        final winner = res['winner'] as int;
        final hs = res['hs'] as int;
        final as = res['as'] as int;
        next.add(winner);
        final hn = findTeam(homeId)?.name ?? '?';
        final an = findTeam(awayId)?.name ?? '?';
        final wn = findTeam(winner)?.name ?? '?';
        results.add('$stage: $hn $hs - $as $an → $wn');
        await db.insert(
            'messages',
            ChatMsg(
              roomId: 'tournament',
              senderName: 'النظام',
              senderRank: 'نظام',
              content: '🏆 $stage: $hn $hs - $as $an — الفائز: $wn',
              createdAt: DateTime.now().millisecondsSinceEpoch,
              kind: 'system',
            ).toMap());
      }
      current = next;
    }

    await db.update(
        'tournaments',
        Tournament(
          id: t.id,
          name: t.name,
          stage: 'done',
          status: 'done',
          createdAt: t.createdAt,
          participantsJson: t.participantsJson,
          matchesJson: jsonEncode(results),
        ).toMap(),
        where: 'id = ?',
        args: [tid]);
    await _notify('match', 'انتهت البطولة', t.name);
    await reload();
  }

  String _stageName(int n) {
    if (n >= 16) return 'دوري 16';
    if (n >= 8) return 'ربع النهائي';
    if (n >= 4) return 'نصف النهائي';
    if (n >= 2) return 'النهائي';
    return 'مباراة';
  }

  Future<Map<String, dynamic>> _playMatch(int homeId, int awayId) async {
    final home = findTeam(homeId);
    final away = findTeam(awayId);
    if (home == null || away == null) {
      return {'winner': homeId, 'hs': 0, 'as': 0};
    }

    final hm = members.where((m) => m.teamId == homeId).toList();
    final am = members.where((m) => m.teamId == awayId).toList();
    if (hm.isEmpty || am.isEmpty) {
      return {'winner': hm.isEmpty ? awayId : homeId, 'hs': 0, 'as': 0};
    }

    final qs = QuestionBank.batch(10);
    int hs = 0, as = 0;
    final perf = <int, int>{};

    for (final q in qs) {
      for (final side in [hm, am]) {
        final a = side[_rng.nextInt(side.length)];
        final chance = ((a.stars + 5) / 40.0).clamp(0.15, 0.95);
        final correct = _rng.nextDouble() < chance;
        if (correct) {
          if (side == hm) {
            hs++;
          } else {
            as++;
          }
          perf[a.id!] = (perf[a.id!] ?? 0) + 1;
        }
      }
    }

    final top = perf.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (int i = 0; i < top.take(3).length; i++) {
      final m = find(top[i].key);
      if (m == null) continue;
      final bonus = [3, 2, 1][i];
      await db.update(
          'members',
          m.copyWith(stars: m.stars + bonus, xp: m.xp + bonus * 10).toMap(),
          where: 'id = ?',
          args: [m.id]);
    }
    return {'winner': hs >= as ? homeId : awayId, 'hs': hs, 'as': as};
  }

  Future<void> _notify(String type, String title, String body) async {
    await db.insert(
        'notifications',
        EmpireNotif(
          type: type,
          title: title,
          body: body,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ).toMap());
  }

  Future<void> sendMessage(String roomId, String content) async {
    final emp = emperor;
    await db.insert(
        'messages',
        ChatMsg(
          roomId: roomId,
          senderId: emp.id,
          senderName: emp.name,
          senderRank: emp.rank,
          content: content,
          createdAt: DateTime.now().millisecondsSinceEpoch,
          kind: 'user',
        ).toMap());

    if (!engine.attendance.contains(roomId)) return;

    List<Member> responders = [];
    if (roomId.startsWith('team:')) {
      final tid = int.tryParse(roomId.split(':').last);
      if (tid != null) {
        responders = members
            .where((m) =>
                m.teamId == tid &&
                (m.status == 'active' || m.status == 'busy'))
            .take(3)
            .toList();
      }
    } else if (roomId.startsWith('council:')) {
      responders = members
          .where((m) =>
              ['مستشار أول', 'مستشار ثانٍ', 'نائب إمبراطور'].contains(m.rank))
          .take(2)
          .toList();
    } else if (roomId == 'admin') {
      responders =
          members.where((m) => m.isLeader).take(2).toList();
    } else if (roomId == 'marketing') {
      responders =
          members.where((m) => m.rank == 'رئيس فريق').take(2).toList();
    } else if (roomId == 'global') {
      responders =
          members.where((m) => m.isLeader).take(2).toList();
    }

    for (final r in responders) {
      await engine.enqueueAi(() async {
        final reply = AiEngine.reply(r, content, roomId);
        await db.insert(
            'messages',
            ChatMsg(
              roomId: roomId,
              senderId: r.id,
              senderName: r.name,
              senderRank: r.rank,
              content: reply,
              createdAt: DateTime.now().millisecondsSinceEpoch,
              kind: 'bot',
            ).toMap());
      });
    }
  }

  String generateReport() {
    final sorted = [...members]..sort((a, b) => b.stars.compareTo(a.stars));
    final top = sorted.isNotEmpty ? sorted.first : null;
    final teamStars = <int, int>{};
    for (final m in members) {
      if (m.teamId != null) {
        teamStars[m.teamId!] = (teamStars[m.teamId!] ?? 0) + m.stars;
      }
    }
    final sortedTeams = [...teams]
      ..sort((a, b) => (teamStars[b.id] ?? 0).compareTo(teamStars[a.id] ?? 0));
    final topTeam = sortedTeams.isNotEmpty ? sortedTeams.first : null;

    return '''
تقرير الإمبراطورية
====================
التاريخ: ${DateTime.now().toIso8601String().substring(0, 10)}
الأعضاء: ${members.length}
الفرق: ${teams.length}
الأقاليم: ${regions.length}
المجالس: ${councils.length}
المهام: ${tasks.length}
الاقتراحات المعلقة: ${proposals.where((p) => p.status == 'pending').length}
البطولات: ${tournaments.length}

أفضل عضو: ${top?.name ?? '—'} (${top?.stars ?? 0} ⭐)
أفضل فريق: ${topTeam?.name ?? '—'} (${teamStars[topTeam?.id] ?? 0} ⭐)
''';
  }
}

// ============================================================
// APP
// ============================================================
class EmpireApp extends StatelessWidget {
  const EmpireApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState()..init(),
      child: MaterialApp(
        title: 'الإمبراطورية',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E40AF)),
        ),
        home: const HomeScreen(),
      ),
    );
  }
}

// ============================================================
// HOME SCREEN
// ============================================================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (!mounted) return;
    final app = context.read<AppState>();
    if (s == AppLifecycleState.paused || s == AppLifecycleState.inactive) {
      app.engine.stop();
    } else if (s == AppLifecycleState.resumed && app.worldOn) {
      app.engine.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.initDone) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإمبراطورية',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF1E40AF),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Icon(app.worldOn ? Icons.pause_circle : Icons.play_circle),
            tooltip: app.worldOn ? 'إيقاف العالم' : 'تشغيل العالم',
            onPressed: () => app.toggleWorld(!app.worldOn),
          ),
          IconButton(
            icon: const Icon(Icons.bar_chart),
            tooltip: 'الإحصائيات',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const StatsScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'مركز الأوامر',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const CommandScreen())),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _section('الغرف الرئيسية', [
            _roomTile(context, 'global', 'الإمبراطورية', 'الغرفة العامة',
                Icons.public, const Color(0xFF1E40AF)),
            _roomTile(context, 'admin', 'غرفة الإدارة', 'الأوامر والقادة',
                Icons.shield, const Color(0xFF7C3AED)),
            _roomTile(context, 'marketing', 'التسويق', 'إعلانات الفرق',
                Icons.campaign, const Color(0xFFBE185D)),
            _roomTile(context, 'tournament', 'البطولات', 'مباريات الفرق',
                Icons.emoji_events, const Color(0xFFD97706)),
          ]),
          _section('الفرق (${app.teams.length})', [
            ...app.teams.map((t) {
              final count = app.members.where((m) => m.teamId == t.id).length;
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: Color(t.color),
                  foregroundColor: Colors.white,
                  child: Text(t.emblem,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                title: Text(t.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('$count عضو${t.isOpen ? '' : ' • مغلق'}'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => _openRoom(context, 'team:${t.id}', t.name),
              );
            }),
          ]),
          _section('المجالس (${app.councils.length})', [
            ...app.councils.map((c) => ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFF065F46),
                    foregroundColor: Colors.white,
                    child: Text(c.name.substring(0, 1)),
                  ),
                  title: Text(c.name),
                  subtitle: const Text('مجلس'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () =>
                      _openRoom(context, 'council:${c.kind}', c.name),
                )),
          ]),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        initiallyExpanded: true,
        children: children,
      ),
    );
  }

  Widget _roomTile(BuildContext context, String roomId, String title,
      String subtitle, IconData icon, Color color) {
    return ListTile(
      leading: CircleAvatar(
          backgroundColor: color,
          foregroundColor: Colors.white,
          child: Icon(icon)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_left),
      onTap: () => _openRoom(context, roomId, title),
    );
  }

  void _openRoom(BuildContext context, String roomId, String title) {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => RoomScreen(roomId: roomId, title: title)));
  }
}

// ============================================================
// ROOM SCREEN
// ============================================================
class RoomScreen extends StatefulWidget {
  final String roomId, title;
  const RoomScreen({super.key, required this.roomId, required this.title});
  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  List<ChatMsg> _msgs = [];
  bool _attendance = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _attendance =
        context.read<AppState>().engine.attendance.contains(widget.roomId);
    _load();
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _load());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final m = await DB.instance.msgs(widget.roomId);
      if (!mounted) return;
      setState(() => _msgs = m);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    } catch (_) {}
  }

  void _toggleAttendance() {
    final app = context.read<AppState>();
    _attendance = !_attendance;
    app.engine.setAttendance(widget.roomId, _attendance);
    setState(() {});
  }

  Future<void> _send() async {
    final t = _ctrl.text.trim();
    if (t.isEmpty) return;
    _ctrl.clear();
    await context.read<AppState>().sendMessage(widget.roomId, t);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final emp = app.emperor;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: const Color(0xFF1E40AF),
        foregroundColor: Colors.white,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: ElevatedButton.icon(
              onPressed: _toggleAttendance,
              icon: Icon(_attendance ? Icons.stop : Icons.how_to_reg),
              label: Text(_attendance ? 'إنهاء الكلام' : 'الحضور'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _attendance ? Colors.red : Colors.green,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: _msgs.isEmpty
              ? Center(
                  child: Text(
                    _attendance
                        ? 'اكتب رسالة لبدء الحديث'
                        : 'اضغط "الحضور" لتشغيل البوتات',
                    style: const TextStyle(color: Colors.black54),
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(12),
                  itemCount: _msgs.length,
                  itemBuilder: (_, i) => _Bubble(msg: _msgs[i], myId: emp.id),
                ),
        ),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: Colors.grey[100],
              border: Border(top: BorderSide(color: Colors.grey[300]!))),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: 'اكتب رسالتك يا إمبراطور...',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24)),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            CircleAvatar(
              backgroundColor: const Color(0xFF1E40AF),
              child: IconButton(
                icon: const Icon(Icons.send, color: Colors.white),
                onPressed: _send,
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMsg msg;
  final int? myId;
  const _Bubble({required this.msg, this.myId});

  @override
  Widget build(BuildContext context) {
    final isMe = msg.senderId == myId && myId != null && msg.kind != 'system';
    final isSystem = msg.kind == 'system';
    final isQuestion = msg.kind == 'question';

    final bg = isSystem
        ? Colors.grey[200]
        : isQuestion
            ? Colors.amber[50]
            : isMe
                ? const Color(0xFF1E40AF)
                : Colors.white;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isMe)
            CircleAvatar(
              radius: 16,
              backgroundColor: isSystem
                  ? Colors.grey[500]
                  : isQuestion
                      ? Colors.orange[700]
                      : Colors.blueGrey[400],
              child: Icon(
                isSystem
                    ? Icons.info_outline
                    : isQuestion
                        ? Icons.help_outline
                        : Icons.person,
                size: 18,
                color: Colors.white,
              ),
            ),
          const SizedBox(width: 6),
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomRight: Radius.circular(isMe ? 4 : 16),
                  bottomLeft: Radius.circular(isMe ? 16 : 4),
                ),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isMe && !isSystem)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        '${msg.senderName} • ${msg.senderRank}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isQuestion
                              ? Colors.orange[900]
                              : Colors.blue[700],
                        ),
                      ),
                    ),
                  Text(
                    msg.content,
                    style: TextStyle(
                      color: isMe ? Colors.white : Colors.black87,
                      fontWeight: isQuestion
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isMe) const SizedBox(width: 6),
          if (isMe)
            CircleAvatar(
              radius: 16,
              backgroundColor: Colors.amber[700],
              child: const Icon(Icons.person, size: 18, color: Colors.white),
            ),
        ],
      ),
    );
  }
}

// ============================================================
// STATS SCREEN
// ============================================================
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final members = [...app.members]..sort((a, b) => b.stars.compareTo(a.stars));

    final teamStars = <int, int>{};
    for (final m in app.members) {
      if (m.teamId != null) {
        teamStars[m.teamId!] = (teamStars[m.teamId!] ?? 0) + m.stars;
      }
    }
    final teamList = [...app.teams]
      ..sort((a, b) => (teamStars[b.id] ?? 0).compareTo(teamStars[a.id] ?? 0));
    final bestTeam = teamList.isNotEmpty ? teamList.first : null;
    final captains = members.where((m) => m.rank == 'رئيس فريق').toList();
    final bestCaptain = captains.isNotEmpty ? captains.first : null;

    return Scaffold(
      appBar: AppBar(
          title: const Text('الإحصائيات'),
          backgroundColor: const Color(0xFF1E40AF),
          foregroundColor: Colors.white),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _statCard('👑 أفضل فريق', bestTeam?.name ?? '—',
              '${teamStars[bestTeam?.id] ?? 0} نجمة'),
          _statCard('⭐ أفضل شخص', members.isNotEmpty ? members.first.name : '—',
              '${members.isNotEmpty ? members.first.stars : 0} نجمة'),
          _statCard('🎖️ أفضل قائد', bestCaptain?.name ?? '—',
              '${bestCaptain?.stars ?? 0} نجمة'),
          const SizedBox(height: 16),
          const Text('أفضل 10 أعضاء',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...members.take(10).toList().asMap().entries.map((e) => Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFF1E40AF),
                    foregroundColor: Colors.white,
                    child: Text('${e.key + 1}'),
                  ),
                  title: Text(e.value.name),
                  subtitle: Text('${e.value.rank} • ${e.value.personality}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.star, color: Colors.amber, size: 16),
                    const SizedBox(width: 4),
                    Text('${e.value.stars}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ]),
                ),
              )),
        ],
      ),
    );
  }

  Widget _statCard(String label, String name, String sub) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: const TextStyle(color: Colors.black54, fontSize: 12)),
          const SizedBox(height: 4),
          Text(name,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text(sub, style: const TextStyle(color: Colors.black54)),
        ]),
      ),
    );
  }
}

// ============================================================
// COMMAND CENTER
// ============================================================
class CommandScreen extends StatefulWidget {
  const CommandScreen({super.key});
  @override
  State<CommandScreen> createState() => _CommandScreenState();
}

class _CommandScreenState extends State<CommandScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 8, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('مركز الأوامر'),
        backgroundColor: const Color(0xFF1E40AF),
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tab,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.amber,
          tabs: const [
            Tab(text: 'الأعضاء'),
            Tab(text: 'الفرق'),
            Tab(text: 'المجالس'),
            Tab(text: 'المهام'),
            Tab(text: 'القوانين'),
            Tab(text: 'البطولات'),
            Tab(text: 'الإشعارات'),
            Tab(text: 'العالم'),
          ],
        ),
      ),
      body: TabBarView(controller: _tab, children: const [
        _MembersTab(),
        _TeamsTab(),
        _CouncilsTab(),
        _TasksTab(),
        _LawsTab(),
        _TournamentsTab(),
        _NotifsTab(),
        _WorldTab(),
      ]),
    );
  }
}

// ============================================================
// TAB: MEMBERS
// ============================================================
class _MembersTab extends StatelessWidget {
  const _MembersTab();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final members = [...app.members]..sort((a, b) => b.stars.compareTo(a.stars));

    return ListView(
      padding: const EdgeInsets.all(8),
      children: members.map((m) {
        final team = m.teamId != null ? app.findTeam(m.teamId!) : null;
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor:
                  m.isLeader ? Colors.amber[700] : Colors.blueGrey,
              foregroundColor: Colors.white,
              child: Text(m.name.isNotEmpty ? m.name.substring(0, 1) : '?'),
            ),
            title: Text(m.name),
            subtitle: Text('${m.rank} • ${m.status} • ⭐ ${m.stars}'
                '${team != null ? ' • ${team.name}' : ''}'),
            trailing: const Icon(Icons.more_vert),
            onTap: () => _actions(context, m),
          ),
        );
      }).toList(),
    );
  }

  void _actions(BuildContext context, Member m) {
    if (m.rank == 'إمبراطور') {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الإمبراطور لا يُدار')));
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(m.name,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.arrow_upward, color: Colors.green),
              title: const Text('ترقية'),
              subtitle: Text(m.canPromote
                  ? 'متاح'
                  : 'يحتاج ${Member.rankReq[m.nextRank] ?? 999999} ⭐'),
              enabled: m.canPromote,
              onTap: m.canPromote
                  ? () {
                      Navigator.pop(ctx);
                      context.read<AppState>().promote(m.id!);
                    }
                  : null,
            ),
            ListTile(
              leading: const Icon(Icons.arrow_downward, color: Colors.orange),
              title: const Text('تنزيل رتبة'),
              onTap: () {
                Navigator.pop(ctx);
                context.read<AppState>().demote(m.id!);
              },
            ),
            ListTile(
              leading: const Icon(Icons.block, color: Colors.red),
              title: const Text('طرد'),
              onTap: () async {
                Navigator.pop(ctx);
                final by = await _pickResponsible(context);
                if (by != null && context.mounted) {
                  context.read<AppState>().kick(m.id!, by);
                }
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.play_circle, color: Colors.green),
              title: const Text('تنشيط'),
              onTap: () {
                Navigator.pop(ctx);
                context.read<AppState>().setStatus(m.id!, 'active');
              },
            ),
            ListTile(
              leading: const Icon(Icons.pause_circle, color: Colors.grey),
              title: const Text('إيقاف'),
              onTap: () {
                Navigator.pop(ctx);
                context.read<AppState>().setStatus(m.id!, 'silent');
              },
            ),
            ListTile(
              leading: const Icon(Icons.lock, color: Colors.deepPurple),
              title: const Text('قفل'),
              onTap: () {
                Navigator.pop(ctx);
                context.read<AppState>().setStatus(m.id!, 'locked');
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.star, color: Colors.amber),
              title: const Text('إضافة نجوم'),
              onTap: () {
                Navigator.pop(ctx);
                _addStars(context, m);
              },
            ),
            ListTile(
              leading: const Icon(Icons.assignment, color: Colors.blue),
              title: const Text('إعطاء مهمة'),
              onTap: () {
                Navigator.pop(ctx);
                _assignTask(context, m);
              },
            ),
          ]),
        ),
      ),
    );
  }

  void _addStars(BuildContext context, Member m) {
    final ctrl = TextEditingController(text: '5');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('نجوم لـ ${m.name}'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'عدد النجوم'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              final n = int.tryParse(ctrl.text) ?? 0;
              if (n != 0) {
                Navigator.pop(ctx);
                context.read<AppState>().addStars(m.id!, n);
              }
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  void _assignTask(BuildContext context, Member m) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('مهمة لـ ${m.name}'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'عنوان المهمة'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              final t = ctrl.text.trim();
              if (t.isNotEmpty) {
                Navigator.pop(ctx);
                context.read<AppState>().assignTask(m.id!, t);
              }
            },
            child: const Text('تعيين'),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// TAB: TEAMS
// ============================================================
class _TeamsTab extends StatelessWidget {
  const _TeamsTab();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return ListView(
      padding: const EdgeInsets.all(8),
      children: app.teams.map((t) {
        final count = app.members.where((m) => m.teamId == t.id).length;
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Color(t.color),
              foregroundColor: Colors.white,
              child: Text(t.emblem,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
            title: Text(t.name),
            subtitle: Text('$count عضو${t.isOpen ? '' : ' • مغلق'}'),
            trailing: const Icon(Icons.more_vert),
            onTap: () => _actions(context, t),
          ),
        );
      }).toList(),
    );
  }

  void _actions(BuildContext context, Team t) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(t.name,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(
                t.isOpen ? Icons.lock : Icons.lock_open,
                color: t.isOpen ? Colors.orange : Colors.green),
            title: Text(t.isOpen ? 'إغلاق الفريق' : 'إعادة فتح الفريق'),
            onTap: () async {
              Navigator.pop(ctx);
              if (t.isOpen) {
                final by = await _pickResponsible(context);
                if (by != null && context.mounted) {
                  context.read<AppState>().closeTeam(t.id!, by);
                }
              } else if (context.mounted) {
                context.read<AppState>().reopenTeam(t.id!);
              }
            },
          ),
        ]),
      ),
    );
  }
}

// ============================================================
// TAB: COUNCILS / PROPOSALS
// ============================================================
class _CouncilsTab extends StatelessWidget {
  const _CouncilsTab();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final pending = app.proposals.where((p) => p.status == 'pending').toList();
    final decided =
        app.proposals.where((p) => p.status != 'pending').toList();

    if (pending.isEmpty && decided.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('لا اقتراحات بعد — ستأتي تلقائياً',
              style: TextStyle(color: Colors.black54)),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        if (pending.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('الاقتراحات المعلّقة',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          ...pending.map((p) => _card(context, p, true)),
        ],
        if (decided.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('القرارات السابقة',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          ...decided.take(20).map((p) => _card(context, p, false)),
        ],
      ],
    );
  }

  Widget _card(BuildContext context, Proposal p, bool canDecide) {
    final color = p.status == 'approved'
        ? Colors.green
        : p.status == 'rejected'
            ? Colors.red
            : Colors.orange;
    final label = p.status == 'pending'
        ? 'معلق'
        : p.status == 'approved'
            ? 'موافق'
            : 'مرفوض';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.account_balance, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(
                child: Text(p.title,
                    style: const TextStyle(fontWeight: FontWeight.bold))),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(label,
                  style: const TextStyle(fontSize: 11, color: Colors.white)),
            ),
          ]),
          const SizedBox(height: 8),
          Text(p.body),
          const SizedBox(height: 8),
          Text('من: ${p.source}',
              style: const TextStyle(fontSize: 11, color: Colors.black54)),
          if (canDecide) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.check),
                  label: const Text('موافقة'),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white),
                  onPressed: () =>
                      context.read<AppState>().decideProposal(p.id!, true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.close),
                  label: const Text('رفض'),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white),
                  onPressed: () =>
                      context.read<AppState>().decideProposal(p.id!, false),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

// ============================================================
// TAB: TASKS
// ============================================================
class _TasksTab extends StatelessWidget {
  const _TasksTab();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final tasks = [...app.tasks]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (tasks.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('لا مهام — عيّن مهمة من تبويب الأعضاء',
              style: TextStyle(color: Colors.black54)),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(8),
      children: tasks.map((t) {
        final assignee =
            t.assignedTo != null ? app.find(t.assignedTo!) : null;
        final team = t.teamId != null ? app.findTeam(t.teamId!) : null;
        final done = t.status == 'done';
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(done ? Icons.check_circle : Icons.pending_actions,
                    color: done ? Colors.green : Colors.orange),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(t.title,
                        style: const TextStyle(fontWeight: FontWeight.bold))),
              ]),
              const SizedBox(height: 6),
              Text(t.desc, style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 6),
              if (assignee != null)
                Text('المنفّذ: ${assignee.name}',
                    style: const TextStyle(fontSize: 12)),
              if (team != null)
                Text('الفريق: ${team.name}',
                    style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 8),
              if (!done)
                Row(children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('إكمال'),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white),
                      onPressed: () =>
                          context.read<AppState>().completeTask(t.id!),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    tooltip: 'حذف',
                    onPressed: () =>
                        context.read<AppState>().deleteTask(t.id!),
                  ),
                ]),
            ]),
          ),
        );
      }).toList(),
    );
  }
}

// ============================================================
// TAB: LAWS
// ============================================================
class _LawsTab extends StatelessWidget {
  const _LawsTab();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return ListView(
      padding: const EdgeInsets.all(8),
      children: app.laws.map((l) => Card(
            child: ListTile(
              title: Text(l.title,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(l.desc),
              trailing: Switch(
                value: l.enabled,
                onChanged: (_) =>
                    context.read<AppState>().toggleLaw(l),
              ),
            ),
          )).toList(),
    );
  }
}

// ============================================================
// TAB: TOURNAMENTS
// ============================================================
class _TournamentsTab extends StatefulWidget {
  const _TournamentsTab();
  @override
  State<_TournamentsTab> createState() => _TournamentsTabState();
}

class _TournamentsTabState extends State<_TournamentsTab> {
  final Set<int> _selected = {};

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final canStart =
        _selected.length >= 2 && _selected.length.isEven;

    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('بطولة جديدة',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('اختر الفرق (عدد زوجي):',
                    style: TextStyle(color: Colors.grey[700])),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: app.teams.map((t) {
                    final sel = _selected.contains(t.id);
                    return FilterChip(
                      label: Text(t.name),
                      selected: sel,
                      onSelected: (v) {
                        setState(() {
                          if (v) {
                            _selected.add(t.id!);
                          } else {
                            _selected.remove(t.id!);
                          }
                        });
                      },
                      backgroundColor: Color(t.color).withOpacity(0.2),
                      selectedColor: Color(t.color),
                      labelStyle:
                          TextStyle(color: sel ? Colors.white : Colors.black87),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.play_arrow),
                    label: Text(
                        'إنشاء البطولة (${_selected.length} فريق)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber[700],
                      foregroundColor: Colors.white,
                    ),
                    onPressed: canStart
                        ? () async {
                            await context
                                .read<AppState>()
                                .createTournament(
                                  'بطولة ${DateTime.now().year}',
                                  _selected.toList(),
                                );
                            setState(() => _selected.clear());
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'تم إنشاء البطولة — اضغط "بدء" لتنفيذها')),
                              );
                            }
                          }
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text('البطولات',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        if (app.tournaments.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(
              child: Text('لا بطولات بعد',
                  style: TextStyle(color: Colors.black54)),
            ),
          ),
        ...app.tournaments.map((t) {
          final done = t.status == 'done';
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.emoji_events,
                        color: done ? Colors.amber : Colors.blue),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(t.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold))),
                  ]),
                  const SizedBox(height: 6),
                  Text('${t.participants.length} فريق'
                      ' • ${done ? 'منتهية' : 'جاهزة'}'),
                  if (done && t.matchLog.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: t.matchLog
                            .map((line) => Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 2),
                                  child: Text(line,
                                      style: const TextStyle(fontSize: 12)),
                                ))
                            .toList(),
                      ),
                    ),
                  ],
                  if (!done) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('بدء المباريات'),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white),
                        onPressed: () async {
                          await context
                              .read<AppState>()
                              .runTournament(t.id!);
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

// ============================================================
// TAB: NOTIFICATIONS
// ============================================================
class _NotifsTab extends StatefulWidget {
  const _NotifsTab();
  @override
  State<_NotifsTab> createState() => _NotifsTabState();
}

class _NotifsTabState extends State<_NotifsTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AppState>().reload();
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.notifs.isEmpty) {
      return const Center(
        child: Text('لا إشعارات بعد',
            style: TextStyle(color: Colors.black54)),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(8),
      children: app.notifs.map((n) {
        final icon = switch (n.type) {
          'promotion' => Icons.arrow_upward,
          'kick' => Icons.block,
          'violation' => Icons.warning,
          'match' => Icons.emoji_events,
          'proposal' => Icons.account_balance,
          'join' => Icons.person_add,
          _ => Icons.info,
        };
        final color = switch (n.type) {
          'promotion' => Colors.green,
          'kick' => Colors.red,
          'violation' => Colors.orange,
          'match' => Colors.amber[700],
          'proposal' => Colors.blue,
          'join' => Colors.teal,
          _ => Colors.grey,
        };
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: color,
              foregroundColor: Colors.white,
              child: Icon(icon, size: 20),
            ),
            title: Text(n.title,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(n.body),
          ),
        );
      }).toList(),
    );
  }
}

// ============================================================
// TAB: WORLD
// ============================================================
class _WorldTab extends StatelessWidget {
  const _WorldTab();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: Icon(app.worldOn ? Icons.pause_circle : Icons.play_circle,
                color: app.worldOn ? Colors.orange : Colors.green),
            title: const Text('تشغيل العالم',
                style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(app.worldOn
                ? 'المحرك يعمل — التوسع والأسئلة نشطة'
                : 'المحرك متوقف — لا أحداث تلقائية'),
            trailing: Switch(
              value: app.worldOn,
              onChanged: (v) => context.read<AppState>().toggleWorld(v),
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.person_add, color: Colors.teal),
            title: const Text('التجنيد التلقائي',
                style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('إضافة أعضاء جدد تلقائياً'),
            trailing: Switch(
              value: app.recruiting,
              onChanged: (v) =>
                  context.read<AppState>().toggleRecruiting(v),
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.refresh),
            title: const Text('تحديث البيانات'),
            onTap: () => context.read<AppState>().reload(),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.description, color: Colors.blue),
            title: const Text('تقرير الإمبراطورية'),
            subtitle: const Text('عرض ملخص كامل'),
            onTap: () => _showReport(context),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('معلومات',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('الأعضاء: ${app.members.length}'),
                Text('الفرق: ${app.teams.length}'),
                Text('الأقاليم: ${app.regions.length}'),
                Text('المجالس: ${app.councils.length}'),
                Text('المهام: ${app.tasks.length}'),
                Text('الاقتراحات: ${app.proposals.length}'),
                Text('البطولات: ${app.tournaments.length}'),
                const Divider(),
                const Text('الأقاليم:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                ...app.regions.map((r) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Color(r.color),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(r.name),
                      ]),
                    )),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showReport(BuildContext context) {
    final report = context.read<AppState>().generateReport();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تقرير الإمبراطورية'),
        content: SingleChildScrollView(
          child: Text(report, style: const TextStyle(fontSize: 13)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق')),
        ],
      ),
    );
  }
}

// ============================================================
// HELPER: اختيار المسؤول المنفّذ
// ============================================================
Future<String?> _pickResponsible(BuildContext context) async {
  final app = context.read<AppState>();
  return showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('اختر المسؤول المنفّذ',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.shield, color: Colors.deepPurple),
            title: const Text('الإدارة العليا'),
            onTap: () => Navigator.pop(ctx, 'الإدارة العليا'),
          ),
          ListTile(
            leading: const Icon(Icons.account_balance, color: Colors.blue),
            title: const Text('مجلس الشيوخ'),
            onTap: () => Navigator.pop(ctx, 'مجلس الشيوخ'),
          ),
          ListTile(
            leading: const Icon(Icons.account_balance, color: Colors.teal),
            title: const Text('مجلس النواب'),
            onTap: () => Navigator.pop(ctx, 'مجلس النواب'),
          ),
          ListTile(
            leading: const Icon(Icons.person, color: Colors.amber),
            title: const Text('الإمبراطور'),
            onTap: () => Navigator.pop(ctx, 'الإمبراطور'),
          ),
          ListTile(
            leading: const Icon(Icons.shuffle, color: Colors.orange),
            title: const Text('عشوائي من المؤهلين'),
            onTap: () {
              final leaders = app.members.where((m) => m.isLeader).toList();
              if (leaders.isEmpty) {
                Navigator.pop(ctx, 'الإدارة العليا');
              } else {
                final picked = leaders[Random().nextInt(leaders.length)];
                Navigator.pop(ctx, picked.name);
              }
            },
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.cancel, color: Colors.grey),
            title: const Text('إلغاء'),
            onTap: () => Navigator.pop(ctx, null),
          ),
        ]),
      ),
    ),
  );
}