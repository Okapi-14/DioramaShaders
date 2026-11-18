using UnityEngine;

/// <summary>
/// Cycle jour/nuit progressif.
/// - Fait tourner la Directional Light (soleil le jour, lune la nuit)
/// - Change sa couleur et son intensité
/// - Envoie aux shaders la direction/couleur de la lumière, l'ambiante, le ciel et la brume
/// Les couleurs sont évaluées selon la hauteur du soleil : 0 = minuit, 0.5 = horizon, 1 = midi.
/// </summary>
[ExecuteAlways]
public class DayNightCycle : MonoBehaviour
{
    [Header("Lumière directionnelle")]
    public Light directionalLight;

    [Header("Temps")]
    [Tooltip("0 = minuit, 0.25 = lever, 0.5 = midi, 0.75 = coucher")]
    [Range(0f, 1f)] public float timeOfDay = 0.3f;
    [Min(1f)] public float dayDurationSeconds = 120f;
    [Tooltip("Fait avancer le temps en mode Play")]
    public bool animate = true;
    [Range(0f, 360f)] public float sunAzimuth = 30f;

    [Header("Soleil")]
    public Gradient sunColor = new Gradient();
    public AnimationCurve sunIntensity = new AnimationCurve();

    [Header("Lune")]
    public Color moonColor = new Color(0.55f, 0.65f, 0.9f);
    [Range(0f, 2f)] public float moonIntensity = 0.35f;

    [Header("Ambiance (selon la hauteur du soleil)")]
    public Gradient ambientColor = new Gradient();
    public Gradient skyZenith = new Gradient();
    public Gradient skyHorizon = new Gradient();
    public Gradient fogColor = new Gradient();

    static readonly int SunDirID     = Shader.PropertyToID("_DioramaSunDir");
    static readonly int SunColorID   = Shader.PropertyToID("_DioramaSunColor");
    static readonly int RealSunDirID = Shader.PropertyToID("_DioramaRealSunDir");
    static readonly int AmbientID    = Shader.PropertyToID("_DioramaAmbient");
    static readonly int FogColorID   = Shader.PropertyToID("_DioramaFogColor");
    static readonly int ZenithID     = Shader.PropertyToID("_DioramaSkyZenith");
    static readonly int HorizonID    = Shader.PropertyToID("_DioramaSkyHorizon");
    static readonly int NightID      = Shader.PropertyToID("_DioramaNight");

    void Reset() => ResetColors();

    void OnEnable()
    {
        // Si les dégradés n'ont jamais été réglés (2 clés blanches par défaut), on met les valeurs par défaut
        if (sunIntensity == null || sunIntensity.length == 0) ResetColors();
        Apply();
    }

    void OnValidate() => Apply();

    void Update()
    {
        if (animate && Application.isPlaying)
            timeOfDay = Mathf.Repeat(timeOfDay + Time.deltaTime / dayDurationSeconds, 1f);
        Apply();
    }

    public void Apply()
    {
        // Angle du soleil : t=0.25 -> horizon est, t=0.5 -> zénith, t=0.75 -> horizon ouest
        float angle = (timeOfDay - 0.25f) * 360f;
        Quaternion sunRot = Quaternion.Euler(angle, sunAzimuth, 0f);
        Vector3 sunDir = -(sunRot * Vector3.forward);          // direction VERS le soleil
        float elev01 = sunDir.y * 0.5f + 0.5f;                  // 0 minuit, 0.5 horizon, 1 midi
        float night = Mathf.Clamp01(-sunDir.y * 4f);

        Quaternion lightRot;
        Color lightCol;
        float lightInt;
        if (sunDir.y >= 0f)
        {
            lightRot = sunRot;
            lightCol = sunColor.Evaluate(elev01);
            lightInt = sunIntensity.Evaluate(elev01);
        }
        else
        {
            // La nuit, la directional light devient la lune (direction opposée)
            lightRot = Quaternion.Euler(angle + 180f, sunAzimuth, 0f);
            lightCol = moonColor;
            lightInt = moonIntensity * Mathf.Clamp01(-sunDir.y * 5f);
        }

        Vector3 mainDir = -(lightRot * Vector3.forward);
        if (directionalLight != null)
        {
            directionalLight.transform.rotation = lightRot;
            directionalLight.color = lightCol;
            directionalLight.intensity = lightInt;
            // Les shaders lisent la lumière depuis la Directional Light de la scène
            mainDir = -directionalLight.transform.forward;
            lightCol = directionalLight.color;
            lightInt = directionalLight.intensity;
        }

        Shader.SetGlobalVector(SunDirID, mainDir);
        Shader.SetGlobalVector(SunColorID, ToLinear(lightCol) * lightInt);
        Shader.SetGlobalVector(RealSunDirID, sunDir);
        Shader.SetGlobalVector(AmbientID, ToLinear(ambientColor.Evaluate(elev01)));
        Shader.SetGlobalVector(FogColorID, ToLinear(fogColor.Evaluate(elev01)));
        Shader.SetGlobalVector(ZenithID, ToLinear(skyZenith.Evaluate(elev01)));
        Shader.SetGlobalVector(HorizonID, ToLinear(skyHorizon.Evaluate(elev01)));
        Shader.SetGlobalFloat(NightID, night);
    }

    static Vector4 ToLinear(Color c)
    {
        return QualitySettings.activeColorSpace == ColorSpace.Linear ? (Vector4)c.linear : (Vector4)c;
    }

    [ContextMenu("Réinitialiser les couleurs")]
    public void ResetColors()
    {
        sunColor = MakeGradient(
            (0.50f, new Color(1.00f, 0.45f, 0.20f)),
            (0.58f, new Color(1.00f, 0.78f, 0.55f)),
            (0.75f, new Color(1.00f, 0.96f, 0.88f)),
            (1.00f, new Color(1.00f, 1.00f, 0.98f)));

        sunIntensity = new AnimationCurve(
            new Keyframe(0.48f, 0f), new Keyframe(0.55f, 0.8f), new Keyframe(0.70f, 1.15f), new Keyframe(1f, 1.25f));

        ambientColor = MakeGradient(
            (0.00f, new Color(0.03f, 0.04f, 0.09f)),
            (0.45f, new Color(0.08f, 0.08f, 0.16f)),
            (0.50f, new Color(0.30f, 0.20f, 0.22f)),
            (0.60f, new Color(0.35f, 0.40f, 0.50f)),
            (1.00f, new Color(0.45f, 0.50f, 0.60f)));

        skyZenith = MakeGradient(
            (0.00f, new Color(0.01f, 0.015f, 0.04f)),
            (0.45f, new Color(0.05f, 0.06f, 0.15f)),
            (0.52f, new Color(0.25f, 0.30f, 0.55f)),
            (0.65f, new Color(0.25f, 0.50f, 0.90f)),
            (1.00f, new Color(0.20f, 0.45f, 0.90f)));

        skyHorizon = MakeGradient(
            (0.00f, new Color(0.02f, 0.03f, 0.07f)),
            (0.46f, new Color(0.20f, 0.12f, 0.20f)),
            (0.51f, new Color(1.00f, 0.50f, 0.25f)),
            (0.60f, new Color(0.70f, 0.80f, 0.95f)),
            (1.00f, new Color(0.75f, 0.85f, 1.00f)));

        fogColor = MakeGradient(
            (0.00f, new Color(0.03f, 0.04f, 0.08f)),
            (0.46f, new Color(0.15f, 0.12f, 0.18f)),
            (0.51f, new Color(0.60f, 0.40f, 0.35f)),
            (0.60f, new Color(0.65f, 0.72f, 0.82f)),
            (1.00f, new Color(0.70f, 0.78f, 0.88f)));
    }

    static Gradient MakeGradient(params (float t, Color c)[] keys)
    {
        var g = new Gradient();
        var ck = new GradientColorKey[keys.Length];
        for (int i = 0; i < keys.Length; i++) ck[i] = new GradientColorKey(keys[i].c, keys[i].t);
        g.SetKeys(ck, new[] { new GradientAlphaKey(1f, 0f), new GradientAlphaKey(1f, 1f) });
        return g;
    }
}
