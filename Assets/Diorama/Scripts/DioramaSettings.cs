using UnityEngine;

/// <summary>
/// Paramètres du monde circulaire, partagés par TOUS les shaders du diorama
/// (terrain, bord, eau, nuages, brume) via des variables globales de shader.
/// Le diorama doit être centré sur l'origine du monde.
/// </summary>
[ExecuteAlways]
public class DioramaSettings : MonoBehaviour
{
    [Header("Monde circulaire")]
    [Min(1f)] public float radius = 40f;
    public float seaLevel = 0f;

    [Header("Relief")]
    [Tooltip("Amplitude des collines")]
    public float heightScale = 4f;
    [Tooltip("Fréquence du bruit (plus petit = reliefs plus larges)")]
    public float noiseScale = 0.04f;
    [Tooltip("Hauteur max des montagnes (au centre)")]
    public float mountainHeight = 14f;
    [Range(0.5f, 4f)] public float mountainSharpness = 1.5f;
    [Tooltip("Change la graine pour obtenir un autre paysage")]
    public Vector2 seed = new Vector2(12.3f, 45.6f);

    static readonly int RadiusID      = Shader.PropertyToID("_DioramaRadius");
    static readonly int SeaLevelID    = Shader.PropertyToID("_DioramaSeaLevel");
    static readonly int HeightScaleID = Shader.PropertyToID("_DioramaHeightScale");
    static readonly int NoiseScaleID  = Shader.PropertyToID("_DioramaNoiseScale");
    static readonly int MountainHID   = Shader.PropertyToID("_DioramaMountainHeight");
    static readonly int MountainSID   = Shader.PropertyToID("_DioramaMountainSharpness");
    static readonly int SeedID        = Shader.PropertyToID("_DioramaSeed");
    // Versions groupées pour les Sub Graphs (une propriété de Sub Graph = une entrée)
    static readonly int ParamsAID     = Shader.PropertyToID("_DioramaParamsA");
    static readonly int ParamsBID     = Shader.PropertyToID("_DioramaParamsB");

    void OnEnable()   => Push();
    void OnValidate() => Push();
    void Update()     => Push();

    public void Push()
    {
        Shader.SetGlobalFloat(RadiusID, radius);
        Shader.SetGlobalFloat(SeaLevelID, seaLevel);
        Shader.SetGlobalFloat(HeightScaleID, heightScale);
        Shader.SetGlobalFloat(NoiseScaleID, noiseScale);
        Shader.SetGlobalFloat(MountainHID, mountainHeight);
        Shader.SetGlobalFloat(MountainSID, mountainSharpness);
        Shader.SetGlobalVector(SeedID, new Vector4(seed.x, seed.y, 0f, 0f));
        // ParamsA = (NoiseScale, HeightScale, MountainHeight, MountainSharpness)
        Shader.SetGlobalVector(ParamsAID, new Vector4(noiseScale, heightScale, mountainHeight, mountainSharpness));
        // ParamsB = (SeedX, SeedY, Radius, SeaLevel)
        Shader.SetGlobalVector(ParamsBID, new Vector4(seed.x, seed.y, radius, seaLevel));
    }
}
