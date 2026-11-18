// =====================================================================
//  DioramaFunctions.hlsl — fonctions pour les nœuds Custom Function
//
//  Dans Shader Graph : nœud Custom Function > Node Settings
//     Type   = File
//     Source = ce fichier
//     Name   = le nom SANS "_float" (ex : TerrainHeight)
//  Puis déclarer les entrées et sorties dans le même ordre et avec les mêmes
//  types que la fonction (les "out" sont les sorties).
//
//  Les variables globales ci-dessous sont envoyées par les scripts
//  DioramaSettings.cs et DayNightCycle.cs : NE PAS les recréer dans le
//  Blackboard des graphes (sinon erreur "redefinition").
// =====================================================================
#ifndef DIORAMA_FUNCTIONS_INCLUDED
#define DIORAMA_FUNCTIONS_INCLUDED

// ---------- Globales : monde (DioramaSettings.cs) ----------
float  _DioramaRadius;
float  _DioramaSeaLevel;
float  _DioramaHeightScale;
float  _DioramaNoiseScale;
float  _DioramaMountainHeight;
float  _DioramaMountainSharpness;
float4 _DioramaSeed;

// ---------- Globales : lumière (DayNightCycle.cs) ----------
float4 _DioramaSunDir;      // direction VERS la directional light
float4 _DioramaSunColor;    // couleur * intensité
float4 _DioramaRealSunDir;  // direction du soleil (pour le ciel)
float4 _DioramaAmbient;
float4 _DioramaFogColor;
float4 _DioramaSkyZenith;
float4 _DioramaSkyHorizon;
float  _DioramaNight;

#ifndef PI
#define PI 3.14159265359
#endif

// =====================================================================
//  Bruits
// =====================================================================
float2 DF_Hash22(float2 p)
{
    float3 p3 = frac(p.xyx * float3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return frac((p3.xx + p3.yz) * p3.zy) * 2.0 - 1.0;
}

float3 DF_Hash33(float3 p3)
{
    p3 = frac(p3 * float3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yxz + 33.33);
    return frac((p3.xxy + p3.yxx) * p3.zyx) * 2.0 - 1.0;
}

float DF_Hash31(float3 p)
{
    p = frac(p * 0.1031);
    p += dot(p, p.zyx + 31.32);
    return frac((p.x + p.y) * p.z);
}

float DF_Noise2(float2 p)
{
    float2 i = floor(p), f = frac(p);
    float2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    float a = dot(DF_Hash22(i),                f);
    float b = dot(DF_Hash22(i + float2(1, 0)), f - float2(1, 0));
    float c = dot(DF_Hash22(i + float2(0, 1)), f - float2(0, 1));
    float d = dot(DF_Hash22(i + float2(1, 1)), f - float2(1, 1));
    return lerp(lerp(a, b, u.x), lerp(c, d, u.x), u.y);
}

float DF_Noise3(float3 p)
{
    float3 i = floor(p), f = frac(p);
    float3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    float n000 = dot(DF_Hash33(i + float3(0,0,0)), f - float3(0,0,0));
    float n100 = dot(DF_Hash33(i + float3(1,0,0)), f - float3(1,0,0));
    float n010 = dot(DF_Hash33(i + float3(0,1,0)), f - float3(0,1,0));
    float n110 = dot(DF_Hash33(i + float3(1,1,0)), f - float3(1,1,0));
    float n001 = dot(DF_Hash33(i + float3(0,0,1)), f - float3(0,0,1));
    float n101 = dot(DF_Hash33(i + float3(1,0,1)), f - float3(1,0,1));
    float n011 = dot(DF_Hash33(i + float3(0,1,1)), f - float3(0,1,1));
    float n111 = dot(DF_Hash33(i + float3(1,1,1)), f - float3(1,1,1));
    return lerp(lerp(lerp(n000, n100, u.x), lerp(n010, n110, u.x), u.y),
                lerp(lerp(n001, n101, u.x), lerp(n011, n111, u.x), u.y), u.z);
}

float DF_FBM2(float2 p, int octaves)
{
    float sum = 0.0, amp = 0.5;
    const float2x2 rot = float2x2(0.8, -0.6, 0.6, 0.8);
    for (int i = 0; i < octaves; i++) { sum += amp * DF_Noise2(p); p = mul(rot, p) * 2.02; amp *= 0.5; }
    return sum; // environ [-0.6, 0.6]
}

float DF_FBM3(float3 p, int octaves)
{
    float sum = 0.0, amp = 0.5;
    for (int i = 0; i < octaves; i++) { sum += amp * DF_Noise3(p); p = p * 2.03 + float3(1.7, 9.2, 3.1); amp *= 0.5; }
    return sum;
}

float DF_Ridged2(float2 p, int octaves)
{
    float sum = 0.0, amp = 0.5, prev = 1.0;
    const float2x2 rot = float2x2(0.8, -0.6, 0.6, 0.8);
    for (int i = 0; i < octaves; i++)
    {
        float n = 1.0 - abs(DF_Noise2(p) * 1.4);
        n *= n;
        sum += n * amp * prev;
        prev = n;
        p = mul(rot, p) * 2.05;
        amp *= 0.5;
    }
    return sum;
}

// =====================================================================
//  Relief (utilisé par le terrain et par les nuages)
// =====================================================================
float DF_Height(float2 xz)
{
    float2 p = xz * _DioramaNoiseScale + _DioramaSeed.xy;
    float  r = length(xz) / max(_DioramaRadius, 0.001);

    float hills = DF_FBM2(p, 5) * _DioramaHeightScale;
    float mountainMask = smoothstep(0.0, 1.0, saturate(1.0 - r * 1.15));
    float mountains = pow(saturate(DF_Ridged2(p * 0.8 + 17.3, 5)), _DioramaMountainSharpness)
                    * _DioramaMountainHeight * mountainMask;

    float h = _DioramaSeaLevel + hills + mountains;
    float edge = smoothstep(0.65, 1.0, r);
    return lerp(h, _DioramaSeaLevel - 3.0, edge * edge);
}

// ---------------------------------------------------------------------
//  [Custom Function] TerrainHeight  — bloc VERTEX du terrain
//  Entrées : PositionWS (Vector3), Epsilon (Float)
//  Sorties : Height (Float), NormalWS (Vector3)
// ---------------------------------------------------------------------
void TerrainHeight_float(float3 PositionWS, float Epsilon, out float Height, out float3 NormalWS)
{
    float2 xz = PositionWS.xz;
    float e = max(Epsilon, 0.001);
    Height = DF_Height(xz);
    float hL = DF_Height(xz - float2(e, 0));
    float hR = DF_Height(xz + float2(e, 0));
    float hD = DF_Height(xz - float2(0, e));
    float hU = DF_Height(xz + float2(0, e));
    NormalWS = normalize(float3(hL - hR, 2.0 * e, hD - hU));
}

// ---------------------------------------------------------------------
//  [Custom Function] TerrainSurface — bloc FRAGMENT du terrain
//  Couleur par altitude + pente, rugosité progressive, spéculaire par surface
//  Entrées : PositionWS (Vector3), NormalWS (Vector3),
//            SandColor, GrassColor, RockColor, SnowColor (Vector3),
//            SandHeight, RockHeight, SnowHeight (Float),
//            RockSlope (Float), DetailLow, DetailHigh (Float),
//            GrassSpec, SnowSpec (Float)
//  Sorties : Albedo (Vector3), Normal (Vector3), Spec (Float), Gloss (Float)
// ---------------------------------------------------------------------
void TerrainSurface_float(float3 PositionWS, float3 NormalWS,
                          float3 SandColor, float3 GrassColor, float3 RockColor, float3 SnowColor,
                          float SandHeight, float RockHeight, float SnowHeight,
                          float RockSlope, float DetailLow, float DetailHigh,
                          float GrassSpec, float SnowSpec,
                          out float3 Albedo, out float3 Normal, out float Spec, out float Gloss)
{
    float3 N = normalize(NormalWS);
    float  h = PositionWS.y - _DioramaSeaLevel;
    float  slope = 1.0 - saturate(N.y);
    float  hj = h + DF_FBM2(PositionWS.xz * 0.3, 3) * 1.5;   // frontières irrégulières
    const float s = 0.6;

    // Poids des couches
    float wGrass = smoothstep(SandHeight - s, SandHeight + s, hj);
    float wRock  = max(smoothstep(RockHeight - s, RockHeight + s, hj),
                       smoothstep(RockSlope - 0.08, RockSlope + 0.08, slope) * wGrass);
    float wSnow  = smoothstep(SnowHeight - s, SnowHeight + s, hj)
                 * (1.0 - smoothstep(0.47, 0.63, slope));

    // Rugosité progressive : le détail augmente avec l'altitude
    float strength = lerp(DetailLow, DetailHigh, saturate(h / max(SnowHeight, 0.01)));
    float2 dp = PositionWS.xz * 0.8;
    const float e = 0.05;
    float d0 = DF_FBM2(dp, 4);
    float dx = DF_FBM2(dp + float2(e, 0), 4);
    float dz = DF_FBM2(dp + float2(0, e), 4);
    Normal = normalize(N + float3(-(dx - d0) / e, 0, -(dz - d0) / e) * strength * 0.35);

    // Couleur empilée : sable -> herbe -> roche -> neige
    float3 grass = GrassColor * lerp(0.75, 1.15, saturate(DF_FBM2(PositionWS.xz * 0.12, 3) * 1.5 + 0.5));
    float3 col = SandColor;
    col = lerp(col, grass,     wGrass);
    col = lerp(col, RockColor, wRock);
    col = lerp(col, SnowColor, wSnow);
    col *= 1.0 + d0 * strength * 0.6;
    col *= lerp(1.0, 0.6, saturate(-h * 0.5));   // sable mouillé sous l'eau
    Albedo = col;

    // Spéculaire selon la surface : herbe mate, roche moyenne, neige brillante
    Spec  = lerp(GrassSpec * 3.0, GrassSpec, wGrass);   // sable un peu brillant -> herbe mate
    Spec  = lerp(Spec, GrassSpec * 4.0, wRock);          // roche
    Spec  = lerp(Spec, SnowSpec, wSnow);                 // neige brillante
    Gloss = lerp(lerp(16.0, 8.0, wGrass), 24.0, wRock);
    Gloss = lerp(Gloss, 96.0, wSnow);
}

// ---------------------------------------------------------------------
//  [Custom Function] DioramaLighting — diffuse + spéculaire (Blinn-Phong)
//  Entrées : Albedo (Vector3), NormalWS (Vector3), ViewDirWS (Vector3),
//            Spec (Float), Gloss (Float)
//  Sortie  : Color (Vector3)
// ---------------------------------------------------------------------
void DioramaLighting_float(float3 Albedo, float3 NormalWS, float3 ViewDirWS, float Spec, float Gloss, out float3 Color)
{
    float3 N = normalize(NormalWS);
    float3 V = normalize(ViewDirWS);
    float3 L = normalize(_DioramaSunDir.xyz);
    float  NdotL = saturate(dot(N, L));

    float3 ambient = _DioramaAmbient.rgb * (0.6 + 0.4 * saturate(N.y));
    float3 diffuse = _DioramaSunColor.rgb * NdotL;

    float3 H = normalize(L + V);
    float  g = max(Gloss, 1.0);
    float  spec = pow(saturate(dot(N, H)), g) * (g + 8.0) / (8.0 * PI) * Spec * saturate(NdotL * 4.0);

    Color = Albedo * (ambient + diffuse) + _DioramaSunColor.rgb * spec;
}

// =====================================================================
//  Eau
// =====================================================================
void DF_Gerstner(float4 wave, float3 p, float t, inout float3 tangent, inout float3 binormal, inout float3 disp)
{
    float st = wave.z;
    float k  = 2.0 * PI / max(wave.w, 0.01);
    float c  = sqrt(9.8 / k);
    float2 d = normalize(wave.xy + 1e-5);
    float f  = k * (dot(d, p.xz) - c * t);
    float a  = st / k;
    tangent  += float3(-d.x * d.x * st * sin(f), d.x * st * cos(f), -d.x * d.y * st * sin(f));
    binormal += float3(-d.x * d.y * st * sin(f), d.y * st * cos(f), -d.y * d.y * st * sin(f));
    disp     += float3(d.x * a * cos(f), a * sin(f), d.y * a * cos(f));
}

// ---------------------------------------------------------------------
//  [Custom Function] WaterWaves — bloc VERTEX de l'eau (3 vagues de Gerstner)
//  Entrées : PositionWS (Vector3), WaveA, WaveB, WaveC (Vector4 : dirX, dirZ, raideur, longueur),
//            Time (Float)
//  Sorties : NewPositionWS (Vector3), NormalWS (Vector3)
// ---------------------------------------------------------------------
void WaterWaves_float(float3 PositionWS, float4 WaveA, float4 WaveB, float4 WaveC, float Time,
                      out float3 NewPositionWS, out float3 NormalWS)
{
    float3 p = float3(PositionWS.x, _DioramaSeaLevel, PositionWS.z);
    float  r = length(p.xz) / max(_DioramaRadius, 0.001);
    float  calm = 1.0 - smoothstep(0.85, 1.0, r);   // pas de vagues au bord du disque

    float3 tangent = float3(1, 0, 0), binormal = float3(0, 0, 1), disp = 0;
    DF_Gerstner(WaveA, p, Time, tangent, binormal, disp);
    DF_Gerstner(WaveB, p, Time, tangent, binormal, disp);
    DF_Gerstner(WaveC, p, Time, tangent, binormal, disp);

    NewPositionWS = p + disp * calm;
    NormalWS = normalize(lerp(float3(0, 1, 0), normalize(cross(binormal, tangent)), calm));
}

// ---------------------------------------------------------------------
//  [Custom Function] WaterSurface — bloc FRAGMENT de l'eau
//  Entrées : PositionWS (Vector3), NormalWS (Vector3), ViewDirWS (Vector3),
//            Depth (Float, épaisseur d'eau), SceneColor (Vector3, fond réfracté),
//            ShallowColor (Vector4, a = opacité), DeepColor (Vector4, a = opacité),
//            DepthMax (Float), FoamDistance (Float), CrestHeight (Float), Time (Float)
//  Sortie  : Color (Vector3)
// ---------------------------------------------------------------------
void WaterSurface_float(float3 PositionWS, float3 NormalWS, float3 ViewDirWS, float Depth, float3 SceneColor,
                        float4 ShallowColor, float4 DeepColor, float DepthMax, float FoamDistance,
                        float CrestHeight, float Time, out float3 Color)
{
    float3 N = normalize(NormalWS);
    float3 V = normalize(ViewDirWS);
    float3 L = normalize(_DioramaSunDir.xyz);
    float  d = max(Depth, 0.0);

    // Couleur et opacité selon la profondeur
    float  t = saturate(d / max(DepthMax, 0.01));
    float3 waterCol = lerp(ShallowColor.rgb, DeepColor.rgb, t);
    float  opacity  = lerp(ShallowColor.a, DeepColor.a, t);
    float  NdotL    = saturate(dot(N, L));
    float3 body     = waterCol * (_DioramaAmbient.rgb + _DioramaSunColor.rgb * (0.4 + 0.6 * NdotL));
    float3 col      = lerp(SceneColor, body, opacity);

    // Reflet du ciel (Fresnel) + spéculaire
    float  fres = pow(1.0 - saturate(dot(N, V)), 5.0);
    float3 sky  = lerp(_DioramaSkyHorizon.rgb, _DioramaSkyZenith.rgb, saturate(reflect(-V, N).y));
    col = lerp(col, sky, fres * 0.6);
    float3 H = normalize(L + V);
    col += _DioramaSunColor.rgb * pow(saturate(dot(N, H)), 180.0) * 1.5 * saturate(NdotL * 4.0);

    // Écume : rivage (eau peu profonde) + crêtes des vagues
    float n1 = DF_Noise2(PositionWS.xz * 2.5 + Time * 0.4) * 0.7 + 0.5;
    float n2 = DF_Noise2(PositionWS.xz * 4.7 - Time * 0.3) * 0.7 + 0.5;
    float shore = 1.0 - saturate(d / max(FoamDistance, 0.01));
    shore *= 0.75 + 0.25 * sin(shore * 10.0 - Time * 2.0);
    float shoreFoam = smoothstep(n1 - 0.08, n1 + 0.08, shore);
    float waveH = (PositionWS.y - _DioramaSeaLevel) / max(CrestHeight, 0.01);
    float crestFoam = smoothstep(0.6, 0.9, waveH) * smoothstep(0.4, 0.7, n2);
    float foam = saturate(shoreFoam + crestFoam);
    float3 foamLit = _DioramaAmbient.rgb + _DioramaSunColor.rgb * (0.5 + 0.5 * NdotL);

    Color = lerp(col, foamLit, foam);
}

// =====================================================================
//  Nuages
// ---------------------------------------------------------------------
//  [Custom Function] Clouds — bloc FRAGMENT des nuages
//  Entrées : PositionWS (Vector3), ViewDirWS (Vector3), Time (Float),
//            NoiseScale (Float), WindDirection (Vector2), WindSpeed (Float), EvolveSpeed (Float),
//            Coverage (Float), CoverageVariation (Float), CoveragePeriod (Float), Softness (Float),
//            MountainBoost (Float), Opacity (Float), CloudColor (Vector3), ShadowColor (Vector3)
//  Sorties : Color (Vector3), Alpha (Float)
// =====================================================================
float DF_CloudNoise(float2 xz, float Time, float NoiseScale, float2 WindDirection, float WindSpeed, float EvolveSpeed)
{
    float2 wind = normalize(WindDirection + 1e-5) * Time * WindSpeed;
    return saturate(DF_FBM3(float3(xz * NoiseScale + wind, Time * EvolveSpeed), 5) * 0.8 + 0.5);
}

void Clouds_float(float3 PositionWS, float3 ViewDirWS, float Time,
                  float NoiseScale, float2 WindDirection, float WindSpeed, float EvolveSpeed,
                  float Coverage, float CoverageVariation, float CoveragePeriod, float Softness,
                  float MountainBoost, float Opacity, float3 CloudColor, float3 ShadowColor,
                  out float3 Color, out float Alpha)
{
    float3 V = normalize(ViewDirWS);
    float3 L = normalize(_DioramaSunDir.xyz);

    // Plus dense au-dessus des montagnes : on relit la hauteur du terrain en dessous
    float mountain = saturate((DF_Height(PositionWS.xz) - _DioramaSeaLevel) / max(_DioramaMountainHeight, 0.01));

    // Couverture qui varie dans le temps
    float coverage = Coverage + sin(Time * 2.0 * PI / max(CoveragePeriod, 0.01)) * CoverageVariation
                   + mountain * MountainBoost;
    float threshold = 1.0 - coverage;

    float n = DF_CloudNoise(PositionWS.xz, Time, NoiseScale, WindDirection, WindSpeed, EvolveSpeed);
    float density = smoothstep(threshold, threshold + Softness, n);

    // Auto-ombrage : densité un peu plus loin vers le soleil
    float nSun = DF_CloudNoise(PositionWS.xz + normalize(L.xz + 1e-5) * 1.5, Time, NoiseScale, WindDirection, WindSpeed, EvolveSpeed);
    float shade = exp(-smoothstep(threshold, threshold + Softness, nSun) * 1.5);

    float3 albedo = lerp(ShadowColor, CloudColor, shade);
    Color = albedo * (_DioramaAmbient.rgb * 1.2 + _DioramaSunColor.rgb * lerp(0.3, 1.0, shade));
    Color += _DioramaSunColor.rgb * pow(saturate(dot(-V, L)), 8.0) * (1.0 - density) * 0.6;

    float edge = 1.0 - smoothstep(0.85, 1.0, length(PositionWS.xz) / max(_DioramaRadius, 0.001));
    Alpha = density * Opacity * edge;
}

// =====================================================================
//  Brume (Fullscreen)
// ---------------------------------------------------------------------
//  [Custom Function] HeightFog
//  Entrées : UV (Vector2, Screen Position), RawDepth (Float, Scene Depth Raw),
//            Density, Falloff, BaseHeight, MaxOpacity (Float)
//  Sorties : Fog (Float, 0..1), FogColor (Vector3)
// =====================================================================
void HeightFog_float(float2 UV, float RawDepth, float Density, float Falloff, float BaseHeight, float MaxOpacity,
                     out float Fog, out float3 FogColor)
{
    FogColor = _DioramaFogColor.rgb;
    Fog = 0.0;

    #if UNITY_REVERSED_Z
        float depth = RawDepth;
        if (depth <= 0.000001) return;          // ciel : pas de brume
    #else
        float depth = lerp(UNITY_NEAR_CLIP_VALUE, 1, RawDepth);
        if (depth >= 0.999999) return;
    #endif

    // Position monde du pixel reconstruite depuis le depth buffer
    float3 posWS  = ComputeWorldSpacePosition(UV, depth, UNITY_MATRIX_I_VP);
    float3 camPos = _WorldSpaceCameraPos;
    float3 ray    = posWS - camPos;
    float  dist   = length(ray);
    float3 dir    = ray / max(dist, 1e-5);

    // L'eau transparente n'est pas dans le depth buffer : on arrête le rayon sur la mer
    if (camPos.y > _DioramaSeaLevel && posWS.y < _DioramaSeaLevel && dir.y < -1e-4)
        dist = (_DioramaSeaLevel - camPos.y) / dir.y;

    // Densité d(y) = Density * exp(-Falloff * (y - BaseHeight)), intégrée le long du rayon
    float a = Density * exp(-Falloff * (camPos.y - BaseHeight));
    float b = clamp(Falloff * dir.y * dist, -80.0, 80.0);
    float integral = a * dist * (abs(b) > 1e-4 ? (1.0 - exp(-b)) / b : 1.0);
    Fog = saturate(1.0 - exp(-integral)) * MaxOpacity;

    // Halo lumineux quand on regarde vers le soleil
    float3 L = normalize(_DioramaSunDir.xyz);
    FogColor += _DioramaSunColor.rgb * pow(saturate(dot(dir, L)), 8.0) * 0.5;
}

// =====================================================================
//  Ciel
// ---------------------------------------------------------------------
//  [Custom Function] Sky
//  Entrées : Direction (Vector3, Position Object), Time (Float),
//            SunColor (Vector3), SunSize (Float), StarDensity (Float), StarAmount (Float)
//  Sortie  : Color (Vector3)
// =====================================================================
void Sky_float(float3 Direction, float Time, float3 SunColor, float SunSize, float StarDensity, float StarAmount,
               out float3 Color)
{
    float3 dir = normalize(Direction);
    float  up  = dir.y;

    float3 sky = lerp(_DioramaSkyHorizon.rgb, _DioramaSkyZenith.rgb, pow(saturate(up), 0.6));
    sky = lerp(sky, _DioramaSkyHorizon.rgb * 0.3, saturate(-up * 3.0));

    float3 S = normalize(_DioramaRealSunDir.xyz);
    float sd = dot(dir, S);
    float sunDisc = 1.0 - smoothstep(SunSize * 0.7, SunSize, 1.0 - sd);
    float sunGlow = pow(saturate(sd), 64.0) * 0.5 + pow(saturate(sd), 6.0) * 0.08;
    sky += SunColor * (sunDisc * 4.0 + sunGlow) * saturate(S.y * 10.0 + 0.5);

    float md = dot(dir, -S);
    sky += float3(0.85, 0.9, 1.0) * (1.0 - smoothstep(SunSize * 0.5, SunSize * 0.7, 1.0 - md)) * _DioramaNight * 2.0;

    float3 cellPos = dir * StarDensity;
    float  h = DF_Hash31(floor(cellPos));
    float  star = step(1.0 - StarAmount, h) * smoothstep(0.35, 0.0, length(frac(cellPos) - 0.5));
    star *= 0.6 + 0.4 * sin(Time * (2.0 + h * 6.0) + h * 50.0);
    sky += star * 1.5 * _DioramaNight * saturate(up * 4.0);

    Color = sky;
}

#endif
