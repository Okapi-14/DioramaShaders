using UnityEngine;
using UnityEngine.Rendering;

/// <summary>
/// Génère le mesh plat utilisé par les shaders :
///  - Disc  : un disque finement subdivisé (terrain, eau, nuages). C'est le shader qui donne le relief.
///  - Skirt : un anneau vertical pour la tranche du diorama.
/// Le mesh n'est pas sauvegardé dans la scène : il est régénéré à l'ouverture.
/// </summary>
[ExecuteAlways]
[RequireComponent(typeof(MeshFilter))]
public class DioramaMeshBuilder : MonoBehaviour
{
    public enum Shape { Disc, Skirt }

    public Shape shape = Shape.Disc;
    [Range(8, 512)] public int resolution = 256;
    [Tooltip("Rayon utilisé si aucun DioramaSettings n'est trouvé")]
    public float fallbackRadius = 40f;

    Mesh _mesh;
    bool _dirty = true;
    float _lastRadius = -1f;
    DioramaSettings _settings;

    void OnEnable()   { _dirty = true; }
    void OnValidate() { _dirty = true; }

    void OnDisable()
    {
        if (_mesh != null)
        {
            if (Application.isPlaying) Destroy(_mesh); else DestroyImmediate(_mesh);
            _mesh = null;
        }
    }

    void Update()
    {
        float r = GetRadius();
        if (_dirty || _mesh == null || !Mathf.Approximately(r, _lastRadius))
            Build(r);
    }

    float GetRadius()
    {
        if (_settings == null) _settings = GetComponentInParent<DioramaSettings>();
        if (_settings == null) _settings = FindFirstObjectByType<DioramaSettings>();
        return _settings != null ? _settings.radius : fallbackRadius;
    }

    void Build(float radius)
    {
        _dirty = false;
        _lastRadius = radius;

        if (_mesh == null)
        {
            _mesh = new Mesh { name = $"Diorama_{shape}", hideFlags = HideFlags.DontSave };
        }
        _mesh.Clear();

        if (shape == Shape.Disc) BuildDisc(_mesh, radius, resolution);
        else                     BuildSkirt(_mesh, radius, resolution);

        // Les vertex sont déplacés dans le shader : on agrandit les bounds pour éviter le culling
        _mesh.bounds = new Bounds(Vector3.zero, new Vector3(radius * 2.2f, 400f, radius * 2.2f));
        GetComponent<MeshFilter>().sharedMesh = _mesh;
    }

    static void BuildDisc(Mesh mesh, float radius, int n)
    {
        int vCount = (n + 1) * (n + 1);
        var verts = new Vector3[vCount];
        var uvs   = new Vector2[vCount];

        for (int z = 0; z <= n; z++)
        for (int x = 0; x <= n; x++)
        {
            float u = x / (float)n;
            float v = z / (float)n;
            var p = new Vector3((u * 2f - 1f) * radius, 0f, (v * 2f - 1f) * radius);
            // Les points hors du cercle sont ramenés sur le cercle -> bord parfaitement rond
            if (p.magnitude > radius) p = p.normalized * radius;
            int i = z * (n + 1) + x;
            verts[i] = p;
            uvs[i]   = new Vector2(u, v);
        }

        var tris = new int[n * n * 6];
        int t = 0;
        for (int z = 0; z < n; z++)
        for (int x = 0; x < n; x++)
        {
            int i0 = z * (n + 1) + x;
            int i1 = i0 + 1;
            int i2 = i0 + (n + 1);
            int i3 = i2 + 1;
            tris[t++] = i0; tris[t++] = i2; tris[t++] = i1;
            tris[t++] = i1; tris[t++] = i2; tris[t++] = i3;
        }

        mesh.indexFormat = vCount > 65535 ? IndexFormat.UInt32 : IndexFormat.UInt16;
        mesh.vertices = verts;
        mesh.uv = uvs;
        mesh.triangles = tris;
        mesh.RecalculateNormals();
    }

    static void BuildSkirt(Mesh mesh, float radius, int segments)
    {
        var verts = new Vector3[(segments + 1) * 2];
        var uvs   = new Vector2[(segments + 1) * 2];

        for (int i = 0; i <= segments; i++)
        {
            float a = i / (float)segments * Mathf.PI * 2f;
            var p = new Vector3(Mathf.Cos(a) * radius, 0f, Mathf.Sin(a) * radius);
            verts[i * 2]     = p; uvs[i * 2]     = new Vector2(i / (float)segments, 1f); // haut
            verts[i * 2 + 1] = p; uvs[i * 2 + 1] = new Vector2(i / (float)segments, 0f); // bas
        }

        var tris = new int[segments * 6];
        int t = 0;
        for (int i = 0; i < segments; i++)
        {
            int a = i * 2, b = a + 1, c = a + 2, d = a + 3;
            tris[t++] = a; tris[t++] = c; tris[t++] = b;
            tris[t++] = b; tris[t++] = c; tris[t++] = d;
        }

        mesh.indexFormat = IndexFormat.UInt16;
        mesh.vertices = verts;
        mesh.uv = uvs;
        mesh.triangles = tris;
        mesh.RecalculateNormals();
    }
}
