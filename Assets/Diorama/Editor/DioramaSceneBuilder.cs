using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

/// <summary>
/// Menu Tools > Diorama > Créer la scène : crée les matériaux et tous les objets du diorama
/// dans la scène ouverte, et active Depth Texture / Opaque Texture dans l'asset URP.
/// </summary>
public static class DioramaSceneBuilder
{
    const string Root = "Assets/Diorama";
    const string MatFolder = Root + "/Materials";

    [MenuItem("Tools/Diorama/Créer la scène")]
    public static void Build()
    {
        if (!AssetDatabase.IsValidFolder(MatFolder))
            AssetDatabase.CreateFolder(Root, "Materials");

        var terrainMat = GetOrCreateMat("Terrain");
        var skirtMat   = GetOrCreateMat("Skirt");
        var waterMat   = GetOrCreateMat("Water");
        var cloudMat   = GetOrCreateMat("Clouds");
        var skyMat     = GetOrCreateMat("Sky");
        GetOrCreateMat("HeightFog"); // à mettre dans le Full Screen Pass Renderer Feature

        // --- Racine ---
        var existing = Object.FindFirstObjectByType<DioramaSettings>();
        if (existing != null) Undo.DestroyObjectImmediate(existing.gameObject);

        var root = new GameObject("Diorama");
        Undo.RegisterCreatedObjectUndo(root, "Créer le diorama");
        var settings = root.AddComponent<DioramaSettings>();

        CreatePart(root, "Terrain", terrainMat, DioramaMeshBuilder.Shape.Disc, 256, 0f);
        CreatePart(root, "Skirt",   skirtMat,   DioramaMeshBuilder.Shape.Skirt, 256, 0f);
        CreatePart(root, "Water",   waterMat,   DioramaMeshBuilder.Shape.Disc, 160, settings.seaLevel);
        CreatePart(root, "Clouds",  cloudMat,   DioramaMeshBuilder.Shape.Disc, 64, 24f);

        // --- Lumière ---
        Light sun = null;
        foreach (var l in Object.FindObjectsByType<Light>(FindObjectsSortMode.None))
            if (l.type == LightType.Directional) { sun = l; break; }
        if (sun == null)
        {
            var go = new GameObject("Directional Light");
            Undo.RegisterCreatedObjectUndo(go, "Créer la lumière");
            sun = go.AddComponent<Light>();
            sun.type = LightType.Directional;
        }
        sun.shadows = LightShadows.None; // tout est unlit : les ombres URP ne servent pas

        var cycle = root.AddComponent<DayNightCycle>();
        cycle.directionalLight = sun;
        cycle.ResetColors();
        cycle.Apply();

        // --- Ciel ---
        RenderSettings.skybox = skyMat;
        RenderSettings.fog = false; // on utilise notre propre brume

        // --- Caméra ---
        var cam = Camera.main;
        if (cam != null)
        {
            cam.farClipPlane = 600f;
            cam.clearFlags = CameraClearFlags.Skybox;
            if (cam.GetComponent<OrbitCamera>() == null) Undo.AddComponent<OrbitCamera>(cam.gameObject);
        }

        // --- URP : textures nécessaires à l'eau (profondeur + réfraction) et à la brume ---
        EnableUrpTextures();

        Selection.activeGameObject = root;
        Debug.Log("[Diorama] Scène créée. Dernière étape : ajoute un 'Full Screen Pass Renderer Feature' " +
                  "sur ton URP Renderer avec le matériau Assets/Diorama/Materials/HeightFog.mat (voir README).");
    }

    static void CreatePart(GameObject root, string name, Material mat, DioramaMeshBuilder.Shape shape, int res, float y)
    {
        // Graphe absent (ex. DG_Skirt dans la version simple) : on ne crée pas l'objet
        if (mat == null) { Debug.Log($"[Diorama] {name} ignoré (pas de graphe DG_{name})."); return; }
        var go = new GameObject(name);
        go.transform.SetParent(root.transform, false);
        go.transform.localPosition = new Vector3(0f, y, 0f);
        go.AddComponent<MeshFilter>();
        var mr = go.AddComponent<MeshRenderer>();
        mr.sharedMaterial = mat;
        mr.shadowCastingMode = ShadowCastingMode.Off;
        mr.receiveShadows = false;
        var builder = go.AddComponent<DioramaMeshBuilder>();
        builder.shape = shape;
        builder.resolution = res;
    }

    // Cherche d'abord le Shader Graph "DG_<nom>", sinon la version HLSL "Diorama/<nom>"
    static Material GetOrCreateMat(string name)
    {
        string path = $"{MatFolder}/{name}.mat";
        var mat = AssetDatabase.LoadAssetAtPath<Material>(path);
        if (mat != null) return mat;

        var shader = Shader.Find($"Shader Graphs/DG_{name}");
        if (shader == null) shader = Shader.Find($"Diorama/{name}");
        if (shader == null)
        {
            Debug.LogWarning($"[Diorama] Pas de shader pour {name} (Shader Graph DG_{name} absent) : ignoré.");
            return null;
        }
        mat = new Material(shader);
        AssetDatabase.CreateAsset(mat, path);
        return mat;
    }

    static void EnableUrpTextures()
    {
        bool found = false;
        void Fix(RenderPipelineAsset asset)
        {
            if (asset is UniversalRenderPipelineAsset urp)
            {
                urp.supportsCameraDepthTexture = true;
                urp.supportsCameraOpaqueTexture = true;
                EditorUtility.SetDirty(urp);
                found = true;
            }
        }

        Fix(GraphicsSettings.defaultRenderPipeline);
        for (int i = 0; i < QualitySettings.count; i++)
            Fix(QualitySettings.GetRenderPipelineAssetAt(i));

        if (found) AssetDatabase.SaveAssets();
        else Debug.LogWarning("[Diorama] Aucun asset URP trouvé : ce projet doit utiliser l'Universal Render Pipeline.");
    }
}
