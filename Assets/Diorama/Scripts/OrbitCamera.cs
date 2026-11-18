using UnityEngine;

/// <summary>
/// Caméra qui tourne lentement autour du diorama (pratique pour la démo).
/// </summary>
[ExecuteAlways]
public class OrbitCamera : MonoBehaviour
{
    public Vector3 target = Vector3.zero;
    public float targetHeight = 3f;
    public float distance = 80f;
    [Range(5f, 89f)] public float pitch = 30f;
    public float yaw = 0f;
    [Tooltip("Degrés par seconde (en mode Play)")]
    public float orbitSpeed = 5f;

    void LateUpdate()
    {
        if (Application.isPlaying) yaw += orbitSpeed * Time.deltaTime;
        Quaternion rot = Quaternion.Euler(pitch, yaw, 0f);
        transform.position = target + Vector3.up * targetHeight + rot * new Vector3(0f, 0f, -distance);
        transform.rotation = rot;
    }
}
