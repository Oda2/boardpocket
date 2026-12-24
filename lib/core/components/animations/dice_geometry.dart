import 'dart:math' as math;

/// Small 3D vector used by the dice renderer. Kept dependency-free so the
/// geometry and orientation math can be unit-tested without Flutter.
class Vec3 {
  final double x;
  final double y;
  final double z;

  const Vec3(this.x, this.y, this.z);

  static const zero = Vec3(0, 0, 0);
  static const unitX = Vec3(1, 0, 0);
  static const unitY = Vec3(0, 1, 0);
  static const unitZ = Vec3(0, 0, 1);

  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);
  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);
  Vec3 operator *(double s) => Vec3(x * s, y * s, z * s);
  Vec3 operator -() => Vec3(-x, -y, -z);

  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;
  Vec3 cross(Vec3 o) =>
      Vec3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);

  double get length => math.sqrt(x * x + y * y + z * z);

  Vec3 normalized() {
    final l = length;
    if (l < 1e-9) return zero;
    return Vec3(x / l, y / l, z / l);
  }
}

/// Unit quaternion for smooth 3D orientation and slerp transitions.
class Quat {
  final double x;
  final double y;
  final double z;
  final double w;

  const Quat(this.x, this.y, this.z, this.w);

  static const identity = Quat(0, 0, 0, 1);

  factory Quat.fromAxisAngle(Vec3 axis, double angle) {
    final a = axis.normalized();
    final half = angle / 2;
    final s = math.sin(half);
    return Quat(a.x * s, a.y * s, a.z * s, math.cos(half));
  }

  /// Converts an orthonormal rotation matrix (stored column-major like
  /// `col[0]` is the image of the local X axis) into a quaternion.
  factory Quat.fromBasis(Vec3 bx, Vec3 by, Vec3 bz) {
    final m00 = bx.x, m10 = bx.y, m20 = bx.z;
    final m01 = by.x, m11 = by.y, m21 = by.z;
    final m02 = bz.x, m12 = bz.y, m22 = bz.z;
    final trace = m00 + m11 + m22;
    double qx, qy, qz, qw;
    if (trace > 0) {
      final s = math.sqrt(trace + 1.0) * 2;
      qw = 0.25 * s;
      qx = (m21 - m12) / s;
      qy = (m02 - m20) / s;
      qz = (m10 - m01) / s;
    } else if (m00 > m11 && m00 > m22) {
      final s = math.sqrt(1.0 + m00 - m11 - m22) * 2;
      qw = (m21 - m12) / s;
      qx = 0.25 * s;
      qy = (m01 + m10) / s;
      qz = (m02 + m20) / s;
    } else if (m11 > m22) {
      final s = math.sqrt(1.0 + m11 - m00 - m22) * 2;
      qw = (m02 - m20) / s;
      qx = (m01 + m10) / s;
      qy = 0.25 * s;
      qz = (m12 + m21) / s;
    } else {
      final s = math.sqrt(1.0 + m22 - m00 - m11) * 2;
      qw = (m10 - m01) / s;
      qx = (m02 + m20) / s;
      qy = (m12 + m21) / s;
      qz = 0.25 * s;
    }
    return Quat(qx, qy, qz, qw).normalized();
  }

  Quat normalized() {
    final l = math.sqrt(x * x + y * y + z * z + w * w);
    if (l < 1e-9) return identity;
    return Quat(x / l, y / l, z / l, w / l);
  }

  Quat operator *(Quat o) => Quat(
    w * o.x + x * o.w + y * o.z - z * o.y,
    w * o.y - x * o.z + y * o.w + z * o.x,
    w * o.z + x * o.y - y * o.x + z * o.w,
    w * o.w - x * o.x - y * o.y - z * o.z,
  ).normalized();

  Vec3 rotate(Vec3 v) {
    final ux = x, uy = y, uz = z;
    // v' = v + 2 * cross(u, cross(u, v) + w * v)
    final cx = uy * v.z - uz * v.y + w * v.x;
    final cy = uz * v.x - ux * v.z + w * v.y;
    final cz = ux * v.y - uy * v.x + w * v.z;
    return Vec3(
      v.x + 2 * (uy * cz - uz * cy),
      v.y + 2 * (uz * cx - ux * cz),
      v.z + 2 * (ux * cy - uy * cx),
    );
  }

  double dot(Quat o) => x * o.x + y * o.y + z * o.z + w * o.w;

  static Quat slerp(Quat a, Quat b, double t) {
    var cosHalf = a.dot(b);
    var bx = b.x, by = b.y, bz = b.z, bw = b.w;
    if (cosHalf < 0) {
      cosHalf = -cosHalf;
      bx = -bx;
      by = -by;
      bz = -bz;
      bw = -bw;
    }
    if (cosHalf > 0.9995) {
      return Quat(
        a.x + (bx - a.x) * t,
        a.y + (by - a.y) * t,
        a.z + (bz - a.z) * t,
        a.w + (bw - a.w) * t,
      ).normalized();
    }
    final half = math.acos(cosHalf.clamp(-1.0, 1.0));
    final sinHalf = math.sin(half);
    final wa = math.sin((1 - t) * half) / sinHalf;
    final wb = math.sin(t * half) / sinHalf;
    return Quat(
      a.x * wa + bx * wb,
      a.y * wa + by * wb,
      a.z * wa + bz * wb,
      a.w * wa + bw * wb,
    ).normalized();
  }
}

/// One face of a die, with a stable local basis so labels stay upright and
/// readable when the face is turned toward the camera.
class DieFace {
  final List<int> vertexIndices;
  final int label;
  final Vec3 center;
  final Vec3 normal;

  /// Local "right" / "up" axes on the face plane (right x up = normal).
  final Vec3 right;
  final Vec3 up;

  /// Distance from [center] to an edge, used to size pips and labels.
  final double inradius;

  const DieFace({
    required this.vertexIndices,
    required this.label,
    required this.center,
    required this.normal,
    required this.right,
    required this.up,
    required this.inradius,
  });
}

class DieMesh {
  final int sides;
  final List<Vec3> vertices;
  final List<DieFace> faces;

  const DieMesh({
    required this.sides,
    required this.vertices,
    required this.faces,
  });

  DieFace faceForValue(int value) {
    for (final face in faces) {
      if (face.label == value) return face;
    }
    return faces.first;
  }

  /// Orientation that turns the face labelled [value] toward the camera,
  /// plus a gentle presentation tilt so adjacent faces show the 3D shape.
  Quat restOrientationFor(int value) {
    final face = faceForValue(value);
    // Rows of this matrix are the face basis: it maps the face's local
    // right/up/normal to world X/Y/Z (camera looks from +Z).
    final qFace = Quat.fromBasis(
      Vec3(face.right.x, face.up.x, face.normal.x),
      Vec3(face.right.y, face.up.y, face.normal.y),
      Vec3(face.right.z, face.up.z, face.normal.z),
    );
    return (_presentationTilt * qFace).normalized();
  }
}

final Quat _presentationTilt =
    Quat.fromAxisAngle(Vec3.unitY, -0.34) *
    Quat.fromAxisAngle(Vec3.unitX, 0.28);

List<DieFace> _buildFaces(List<Vec3> vertices, List<_FaceSpec> specs) {
  final faces = <DieFace>[];
  for (final spec in specs) {
    final n = spec.normal.normalized();
    final dots = vertices.map((v) => v.dot(n)).toList();
    final maxDot = dots.reduce(math.max);
    final selected = <int>[];
    for (var i = 0; i < vertices.length; i++) {
      if (dots[i] >= maxDot - 1e-5) selected.add(i);
    }
    if (selected.length < 3) continue;

    var center = Vec3.zero;
    for (final i in selected) {
      center = center + vertices[i];
    }
    center = center * (1 / selected.length);

    // Orthonormal plane basis for ordering the vertices.
    var helper = Vec3.unitY;
    if (n.dot(helper).abs() > 0.9) helper = Vec3.unitX;
    final e1 = n.cross(helper).normalized();
    final e2 = n.cross(e1).normalized();

    selected.sort((a, b) {
      final da = vertices[a] - center;
      final db = vertices[b] - center;
      final aa = math.atan2(da.dot(e2), da.dot(e1));
      final ab = math.atan2(db.dot(e2), db.dot(e1));
      return aa.compareTo(ab);
    });

    // Ensure outward winding.
    var newell = Vec3.zero;
    for (var i = 0; i < selected.length; i++) {
      final a = vertices[selected[i]];
      final b = vertices[selected[(i + 1) % selected.length]];
      newell = newell + a.cross(b);
    }
    if (newell.dot(n) < 0) {
      final reversed = selected.reversed.toList();
      selected
        ..clear()
        ..addAll(reversed);
    }

    // Text/pip up vector: project world up onto the face plane. For faces
    // near horizontal, fall back to Z then X so labels stay oriented.
    var up = Vec3.unitY - n * n.y;
    if (up.length < 0.2) up = Vec3.unitZ - n * n.z;
    if (up.length < 0.2) up = Vec3.unitX - n * n.x;
    up = up.normalized();
    final right = up.cross(n).normalized();

    var inradius = double.infinity;
    for (var i = 0; i < selected.length; i++) {
      final a = vertices[selected[i]];
      final b = vertices[selected[(i + 1) % selected.length]];
      final edge = b - a;
      final dist = (center - a).cross(edge).length / edge.length;
      if (dist < inradius) inradius = dist;
    }

    faces.add(
      DieFace(
        vertexIndices: selected,
        label: spec.label,
        center: center,
        normal: n,
        right: right,
        up: up,
        inradius: inradius,
      ),
    );
  }
  return faces;
}

class _FaceSpec {
  final Vec3 normal;
  final int label;
  const _FaceSpec(this.normal, this.label);
}

List<Vec3> _normalizeVertices(List<Vec3> raw) {
  double maxLength = 0;
  for (final v in raw) {
    maxLength = math.max(maxLength, v.length);
  }
  if (maxLength < 1e-9) return raw;
  return raw.map((v) => v * (1 / maxLength)).toList();
}

DieMesh _platonic({
  required int sides,
  required List<Vec3> vertices,
  required List<_FaceSpec> specs,
  double scale = 1,
}) {
  final unit = _normalizeVertices(vertices);
  final scaled = unit.map((v) => v * scale).toList();
  return DieMesh(
    sides: sides,
    vertices: scaled,
    faces: _buildFaces(scaled, specs),
  );
}

DieMesh _buildD6() {
  final v = <Vec3>[];
  for (final x in [-1.0, 1.0]) {
    for (final y in [-1.0, 1.0]) {
      for (final z in [-1.0, 1.0]) {
        v.add(Vec3(x, y, z));
      }
    }
  }
  // Opposite faces sum to 7; 1, 2, 3 meet at a corner like a real die.
  const specs = [
    _FaceSpec(Vec3(0, 0, 1), 1),
    _FaceSpec(Vec3(1, 0, 0), 2),
    _FaceSpec(Vec3(0, 1, 0), 3),
    _FaceSpec(Vec3(0, -1, 0), 4),
    _FaceSpec(Vec3(-1, 0, 0), 5),
    _FaceSpec(Vec3(0, 0, -1), 6),
  ];
  return _platonic(sides: 6, vertices: v, specs: specs, scale: 1.10);
}

DieMesh _buildD4() {
  final raw = [
    const Vec3(1, 1, 1),
    const Vec3(1, -1, -1),
    const Vec3(-1, 1, -1),
    const Vec3(-1, -1, 1),
  ];
  final unit = _normalizeVertices(raw);
  final specs = <_FaceSpec>[];
  for (var i = 0; i < unit.length; i++) {
    specs.add(_FaceSpec(-unit[i], i + 1));
  }
  return _platonic(sides: 4, vertices: raw, specs: specs, scale: 1.08);
}

DieMesh _buildD8() {
  final raw = [
    const Vec3(1, 0, 0),
    const Vec3(-1, 0, 0),
    const Vec3(0, 1, 0),
    const Vec3(0, -1, 0),
    const Vec3(0, 0, 1),
    const Vec3(0, 0, -1),
  ];
  final specs = <_FaceSpec>[];
  final normals = <Vec3>[];
  for (final sx in [-1.0, 1.0]) {
    for (final sy in [-1.0, 1.0]) {
      for (final sz in [-1.0, 1.0]) {
        normals.add(Vec3(sx, sy, sz));
      }
    }
  }
  for (var i = 0; i < normals.length; i++) {
    specs.add(_FaceSpec(normals[i], i + 1));
  }
  return _platonic(sides: 8, vertices: raw, specs: specs, scale: 1.04);
}

DieMesh _buildD12() {
  const phi = 1.618033988749895;
  final raw = <Vec3>[];
  for (final x in [-1.0, 1.0]) {
    for (final y in [-1.0, 1.0]) {
      for (final z in [-1.0, 1.0]) {
        raw.add(Vec3(x, y, z));
      }
    }
  }
  for (final s1 in [-1.0, 1.0]) {
    for (final s2 in [-1.0, 1.0]) {
      raw.add(Vec3(0, s1 / phi, s2 * phi));
      raw.add(Vec3(s1 / phi, s2 * phi, 0));
      raw.add(Vec3(s1 * phi, 0, s2 / phi));
    }
  }
  // Face normals are the 12 vertices of an icosahedron.
  final normals = <Vec3>[];
  for (final s1 in [-1.0, 1.0]) {
    for (final s2 in [-1.0, 1.0]) {
      normals.add(Vec3(0, s1 * phi, s2));
      normals.add(Vec3(s1, 0, s2 * phi));
      normals.add(Vec3(s1 * phi, s2, 0));
    }
  }
  final specs = <_FaceSpec>[];
  for (var i = 0; i < normals.length; i++) {
    specs.add(_FaceSpec(normals[i], i + 1));
  }
  return _platonic(sides: 12, vertices: raw, specs: specs, scale: 1.12);
}

DieMesh _buildD20() {
  const phi = 1.618033988749895;
  final raw = <Vec3>[];
  for (final s1 in [-1.0, 1.0]) {
    for (final s2 in [-1.0, 1.0]) {
      raw.add(Vec3(0, s1, s2 * phi));
      raw.add(Vec3(s1, s2 * phi, 0));
      raw.add(Vec3(s1 * phi, 0, s2));
    }
  }
  // Face normals are the 20 vertices of a dodecahedron.
  final normals = <Vec3>[];
  for (final x in [-1.0, 1.0]) {
    for (final y in [-1.0, 1.0]) {
      for (final z in [-1.0, 1.0]) {
        normals.add(Vec3(x, y, z));
      }
    }
  }
  for (final s1 in [-1.0, 1.0]) {
    for (final s2 in [-1.0, 1.0]) {
      normals.add(Vec3(0, s1 * phi, s2 / phi));
      normals.add(Vec3(s1 / phi, 0, s2 * phi));
      normals.add(Vec3(s1 * phi, s2 / phi, 0));
    }
  }
  final specs = <_FaceSpec>[];
  for (var i = 0; i < normals.length; i++) {
    specs.add(_FaceSpec(normals[i], i + 1));
  }
  return _platonic(sides: 20, vertices: raw, specs: specs, scale: 1.10);
}

/// Dual of a regular pentagonal antiprism -> pentagonal trapezohedron, the
/// classic d10 with 10 kite-shaped faces.
DieMesh _buildD10() {
  const count = 5;
  const r = 1.0;
  const h = 0.5;
  final primal = <Vec3>[];
  // Top ring: 0..4, bottom ring: 5..9.
  for (var k = 0; k < count; k++) {
    final a = 2 * math.pi * k / count;
    primal.add(Vec3(r * math.cos(a), r * math.sin(a), h));
  }
  for (var k = 0; k < count; k++) {
    final a = 2 * math.pi * (k + 0.5) / count;
    primal.add(Vec3(r * math.cos(a), r * math.sin(a), -h));
  }
  final primalFaces = <List<int>>[];
  primalFaces.add([0, 1, 2, 3, 4]); // top pentagon
  primalFaces.add([5, 6, 7, 8, 9]); // bottom pentagon
  for (var k = 0; k < count; k++) {
    final k1 = (k + 1) % count;
    // Top triangle (A_k, A_k+1, B_k) and bottom (B_k, B_k+1, A_k+1).
    primalFaces.add([k, k1, count + k]);
    primalFaces.add([count + k, count + k1, k1]);
  }
  // Polar dual vertices: face normal scaled so that every incident primal
  // vertex has dot product 1 with it. This keeps each dual face planar even
  // though the pentagon and triangle faces sit at different distances.
  final dual = <Vec3>[];
  for (final face in primalFaces) {
    var newell = Vec3.zero;
    for (var i = 0; i < face.length; i++) {
      final a = primal[face[i]];
      final b = primal[face[(i + 1) % face.length]];
      newell = newell + a.cross(b);
    }
    var n = newell.normalized();
    if (n.dot(primal[face.first]) < 0) n = -n;
    final h = n.dot(primal[face.first]);
    dual.add(n * (1 / h));
  }
  // Scale uniformly so the die fills the same visual extent as the others.
  var maxLen = 0.0;
  for (final d in dual) {
    maxLen = math.max(maxLen, d.length);
  }
  final scaledDual = dual.map((d) => d * (1.15 / maxLen)).toList();

  // Each dual face corresponds to a primal vertex; _buildFaces picks the
  // incident dual vertices by maximum dot product with that vertex direction.
  final specs = <_FaceSpec>[];
  for (var vi = 0; vi < primal.length; vi++) {
    specs.add(_FaceSpec(primal[vi].normalized(), vi + 1));
  }
  final rawFaces = _buildFaces(scaledDual, specs);
  final faces = <DieFace>[];
  for (var i = 0; i < rawFaces.length; i++) {
    final f = rawFaces[i];
    faces.add(
      DieFace(
        vertexIndices: f.vertexIndices,
        label: i + 1,
        center: f.center,
        normal: f.normal,
        right: f.right,
        up: f.up,
        inradius: f.inradius,
      ),
    );
  }
  return DieMesh(sides: 10, vertices: scaledDual, faces: faces);
}

DieFace _makeFace(List<Vec3> vertices, List<int> indices, int label) {
  var center = Vec3.zero;
  for (final i in indices) {
    center = center + vertices[i];
  }
  center = center * (1 / indices.length);

  var newell = Vec3.zero;
  for (var i = 0; i < indices.length; i++) {
    final a = vertices[indices[i]];
    final b = vertices[indices[(i + 1) % indices.length]];
    newell = newell + a.cross(b);
  }
  var normal = newell.normalized();
  var ordered = List<int>.from(indices);
  if (normal.dot(center) < 0) {
    normal = -normal;
    ordered = ordered.reversed.toList();
  }

  var up = Vec3.unitY - normal * normal.y;
  if (up.length < 0.2) up = Vec3.unitZ - normal * normal.z;
  if (up.length < 0.2) up = Vec3.unitX - normal * normal.x;
  up = up.normalized();
  final right = up.cross(normal).normalized();

  var inradius = double.infinity;
  for (var i = 0; i < ordered.length; i++) {
    final a = vertices[ordered[i]];
    final b = vertices[ordered[(i + 1) % ordered.length]];
    final edge = b - a;
    final dist = (center - a).cross(edge).length / edge.length;
    if (dist < inradius) inradius = dist;
  }

  return DieFace(
    vertexIndices: ordered,
    label: label,
    center: center,
    normal: normal,
    right: right,
    up: up,
    inradius: inradius,
  );
}

/// 100-triangle faceted ball: 2 poles + 5 staggered rings of 10 vertices
/// (52 vertices, 100 faces by Euler), giving uniform facets like a d100.
DieMesh _buildD100() {
  const lon = 10;
  const ringCount = 5;
  final vertices = <Vec3>[const Vec3(0, 0, 1)]; // north pole
  for (var j = 1; j <= ringCount; j++) {
    final polar = math.pi * j / (ringCount + 1);
    final z = math.cos(polar);
    final radius = math.sin(polar);
    final offset = (j.isOdd ? 0.0 : math.pi / lon);
    for (var k = 0; k < lon; k++) {
      final a = 2 * math.pi * k / lon + offset;
      vertices.add(Vec3(math.cos(a) * radius, math.sin(a) * radius, z));
    }
  }
  final southIndex = vertices.length;
  vertices.add(const Vec3(0, 0, -1));

  int ringIndex(int ring, int k) {
    final kk = k % lon;
    return 1 + (ring - 1) * lon + kk;
  }

  final faceIndices = <List<int>>[];
  // North cap.
  for (var k = 0; k < lon; k++) {
    faceIndices.add([0, ringIndex(1, k), ringIndex(1, k + 1)]);
  }
  // Bands between rings.
  for (var ring = 1; ring < ringCount; ring++) {
    final lowOdd = ring.isOdd;
    for (var k = 0; k < lon; k++) {
      final int p0, p1, q0, q1;
      if (lowOdd) {
        // low ring offset 0, high ring offset pi/lon.
        p0 = ringIndex(ring, k);
        p1 = ringIndex(ring, k + 1);
        q0 = ringIndex(ring + 1, k);
        q1 = ringIndex(ring + 1, k + 1);
      } else {
        // low ring offset pi/lon, high ring offset 0.
        p0 = ringIndex(ring + 1, k);
        p1 = ringIndex(ring + 1, k + 1);
        q0 = ringIndex(ring, k);
        q1 = ringIndex(ring, k + 1);
      }
      faceIndices.add([p0, q0, p1]);
      faceIndices.add([p1, q0, q1]);
    }
  }
  // South cap.
  for (var k = 0; k < lon; k++) {
    faceIndices.add([
      southIndex,
      ringIndex(ringCount, k),
      ringIndex(ringCount, k + 1),
    ]);
  }

  final faces = <DieFace>[];
  for (var i = 0; i < faceIndices.length; i++) {
    faces.add(_makeFace(vertices, faceIndices[i], i + 1));
  }
  return DieMesh(sides: 100, vertices: vertices, faces: faces);
}

class DiceGeometry {
  static final Map<int, DieMesh> _cache = {};

  static DieMesh of(int sides) {
    return _cache.putIfAbsent(sides, () {
      switch (sides) {
        case 4:
          return _buildD4();
        case 6:
          return _buildD6();
        case 8:
          return _buildD8();
        case 10:
          return _buildD10();
        case 12:
          return _buildD12();
        case 20:
          return _buildD20();
        case 100:
          return _buildD100();
        default:
          return _buildD6();
      }
    });
  }
}
