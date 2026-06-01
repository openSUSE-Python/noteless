// Copyright (c) 2015, Anders Holmgren. All rights reserved. Use of this source code
// is governed by a BSD-style license that can be found in the LICENSE file.

/// Serializes [node] into a String and returns it.
String toYamlString(dynamic node) {
  final sb = StringBuffer();
  writeYamlString(node, sb);
  return sb.toString();
}

/// Serializes [node] into a String and writes it to the [sink].
void writeYamlString(dynamic node, StringSink sink) {
  _writeYamlString(node, 0, sink, true);
}

void _writeYamlString(
  dynamic node,
  int indent,
  StringSink ss,
  bool isTopLevel,
) {
  if (node is Map) {
    _mapToYamlString(node, indent, ss, isTopLevel);
  } else if (node is Iterable) {
    _listToYamlString(node, indent, ss, isTopLevel);
  } else if (node is String) {
    ss..writeln('"${_escapeString(node)}"');
  } else if (node is double) {
    ss.writeln("!!float $node");
  } else {
    ss.writeln(node);
  }
}

String _escapeString(String s) =>
    s.replaceAll('"', r'\"').replaceAll("\n", r"\n");

void _mapToYamlString(Map node, int indent, StringSink ss, bool isTopLevel) {
  if (!isTopLevel) {
    ss.writeln();
    indent += 2;
  }

  final keys = _sortKeys(node);

  for (var k in keys) {
    final v = node[k];
    _writeIndent(indent, ss);
    ss
      ..write(k)
      ..write(': ');
    _writeYamlString(v, indent, ss, false);
  }
}

Iterable<String> _sortKeys(Map m) {
  final simple = <String>[];
  final maps = <String>[];
  final other = <String>[];

  m.forEach((k, v) {
    final key = k.toString();
    if (v is String) {
      simple.add(key);
    } else if (v is Map) {
      maps.add(key);
    } else {
      other.add(key);
    }
  });

  return concat([simple..sort(), maps..sort(), other..sort()]).cast<String>();
}

void _listToYamlString(
  Iterable node,
  int indent,
  StringSink ss,
  bool isTopLevel,
) {
  if (!isTopLevel) {
    ss.writeln();
    indent += 2;
  }

  for (var v in node) {
    _writeIndent(indent, ss);
    ss.write('- ');
    _writeYamlString(v, indent, ss, false);
  }
}

void _writeIndent(int indent, StringSink ss) => ss.write(' ' * indent);

// Copyright 2013 Google Inc. All Rights Reserved.
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

Iterable<T> concat<T>(Iterable<Iterable<T>> iterables) =>
    iterables.expand<T>((x) => x);
