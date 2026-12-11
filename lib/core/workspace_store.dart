import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class WorkspaceStore extends ChangeNotifier {
  WorkspaceStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _storageKey = 'ssh_helper_workspace_v1';
  static const _vault = FlutterSecureStorage();
  final SharedPreferencesAsync _preferences;
  final _hosts = <HostProfile>[];
  final _snippets = <Snippet>[];
  final _knownHosts = <String, String>{};
  final _demoFavorites = <String, bool>{};
  Future<void> _pendingSave = Future.value();

  bool demoEnabled = kIsWeb;
  double fontSize = 13;
  String? storageError;

  List<HostProfile> get savedHosts => List.unmodifiable(_hosts);
  List<HostProfile> get hosts => [
    ..._hosts,
    if (demoEnabled)
      ...exampleHosts.map(
        (host) => host.withFavorite(_demoFavorites[host.id] ?? host.favorite),
      ),
  ];
  List<Snippet> get snippets => [..._snippets, ...builtInSnippets];
  Map<String, String> get knownHosts => Map.unmodifiable(_knownHosts);

  Future<void> load() async {
    try {
      final raw = await _preferences.getString(_storageKey);
      if (raw == null) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final backup = _parseBackup(data);
      final known = Map<String, String>.from(data['knownHosts'] as Map? ?? {});
      final favorites = Map<String, bool>.from(
        data['demoFavorites'] as Map? ?? {},
      );
      _hosts.addAll(backup.hosts);
      _snippets.addAll(backup.snippets);
      _knownHosts.addAll(known);
      _demoFavorites.addAll(favorites);
      demoEnabled = data['demoEnabled'] as bool? ?? kIsWeb;
      fontSize = (data['fontSize'] as num? ?? 13).clamp(11, 20).toDouble();
    } catch (_) {
      storageError = '无法读取上次的工作区设置。';
    }
  }

  Map<String, Object> _backup() => {
    'version': 1,
    'hosts': _hosts.map((host) => host.toJson()).toList(),
    'snippets': _snippets.map((snippet) => snippet.toJson()).toList(),
  };

  String exportBackup() =>
      const JsonEncoder.withIndent('  ').convert(_backup());

  ({List<HostProfile> hosts, List<Snippet> snippets}) _parseBackup(
    Map<String, dynamic> data,
  ) {
    if (data['version'] != 1) throw const FormatException('备份版本不受支持');
    final hosts = data['hosts'] as List<dynamic>;
    final snippets = data['snippets'] as List<dynamic>;
    if (hosts.length > 1000 || snippets.length > 1000) {
      throw const FormatException('备份中的条目过多');
    }
    return (
      hosts: hosts
          .map((item) => HostProfile.fromJson(item as Map<String, dynamic>))
          .toList(),
      snippets: snippets
          .map((item) => Snippet.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  int importBackup(String raw) {
    final backup = _parseBackup(jsonDecode(raw) as Map<String, dynamic>);
    final hostIds = _hosts.map((host) => host.id).toSet();
    final snippetIds = _snippets.map((snippet) => snippet.id).toSet();
    final newHosts = backup.hosts
        .where((host) => hostIds.add(host.id))
        .toList();
    final newSnippets = backup.snippets
        .where((snippet) => snippetIds.add(snippet.id))
        .toList();
    if (hostIds.length > 1000 || snippetIds.length > 1000) {
      throw const FormatException('导入后条目数量超出上限');
    }
    _hosts.addAll(newHosts);
    _snippets.addAll(newSnippets);
    _changed();
    return newHosts.length + newSnippets.length;
  }

  void _changed() {
    notifyListeners();
    final encoded = jsonEncode({
      ..._backup(),
      'demoEnabled': demoEnabled,
      'fontSize': fontSize,
      'knownHosts': _knownHosts,
      'demoFavorites': _demoFavorites,
    });
    _pendingSave = _pendingSave.then((_) async {
      try {
        await _preferences.setString(_storageKey, encoded);
        if (storageError != null) {
          storageError = null;
          notifyListeners();
        }
      } catch (_) {
        storageError = '无法保存工作区配置，请检查本地存储权限。';
        notifyListeners();
      }
    });
  }

  void putHost(HostProfile host) {
    final index = _hosts.indexWhere((item) => item.id == host.id);
    if (index == -1) {
      _hosts.add(host);
    } else {
      _hosts[index] = host;
    }
    _changed();
  }

  Future<void> removeHost(HostProfile host) async {
    await forgetCredentials(host);
    _hosts.removeWhere((item) => item.id == host.id);
    _changed();
  }

  void toggleFavorite(HostProfile host) {
    if (host.demo) {
      _demoFavorites[host.id] = !host.favorite;
      _changed();
    } else {
      putHost(host.withFavorite(!host.favorite));
    }
  }

  void putSnippet(Snippet snippet) {
    final index = _snippets.indexWhere((item) => item.id == snippet.id);
    if (index == -1) {
      _snippets.insert(0, snippet);
    } else {
      _snippets[index] = snippet;
    }
    _changed();
  }

  void removeSnippet(Snippet snippet) {
    _snippets.removeWhere((item) => item.id == snippet.id);
    _changed();
  }

  void setFontSize(double value) {
    fontSize = value;
    _changed();
  }

  void setDemoEnabled(bool value) {
    demoEnabled = value;
    _changed();
  }

  void trustHost(HostProfile host, String fingerprint) {
    _knownHosts[host.keyId] = fingerprint;
    _changed();
  }

  void forgetHostKey(String endpoint) {
    _knownHosts.remove(endpoint);
    _changed();
  }

  List<HostProfile> connectionRoute(HostProfile target) {
    final route = <HostProfile>[target];
    final seen = {target.keyId};
    while (route.last.jumpId != null) {
      final next = _hosts
          .where((host) => host.id == route.last.jumpId)
          .firstOrNull;
      if (next == null) throw const FormatException('找不到跳板主机，请检查主机配置。');
      if (!seen.add(next.keyId)) throw const FormatException('跳板主机路径存在循环。');
      route.add(next);
    }
    return route.reversed.toList();
  }

  String _credentialKey(HostProfile host) =>
      'ssh-helper.credentials.${host.id}';

  Future<Credentials?> credentialsFor(HostProfile host) async {
    if (kIsWeb || host.auth == HostAuth.interactive) return null;
    final raw = await _vault.read(key: _credentialKey(host));
    if (raw == null) return null;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    if (data['address'] != host.address || data['auth'] != host.auth.name) {
      return null;
    }
    return Credentials.fromJson(data);
  }

  Future<void> rememberCredentials(
    HostProfile host,
    Credentials credentials,
  ) async {
    if (kIsWeb || host.auth == HostAuth.interactive) return;
    await _vault.write(
      key: _credentialKey(host),
      value: jsonEncode({
        ...credentials.toJson(),
        'address': host.address,
        'auth': host.auth.name,
      }),
    );
  }

  Future<void> forgetCredentials(HostProfile host) async {
    if (kIsWeb) return;
    await _vault.delete(key: _credentialKey(host));
  }
}
