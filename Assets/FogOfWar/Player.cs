using UnityEngine;

public class Player : MonoBehaviour
{
    [SerializeField] private int worldSize;
    [SerializeField] private int clearedAreaSize = 10;
    [SerializeField] private Material fogOfWarRT;
    [SerializeField] private int texSize = 1024;


    private Texture2D clearTexture;
    
    
    void Start()
    {
        clearTexture = new Texture2D(texSize, texSize, TextureFormat.ARGB32, false);
        for (int x = 0; x < texSize; x++)
        {
            for (int y = 0; y < texSize; y++)
            {
                clearTexture.SetPixel(x, y, Color.white);
            }
        }
        clearTexture.Apply();
    }

    
    void Update()
    {
        // Conversion from world space to texture space
        Vector3 positionWS = transform.position;
        Vector2Int texel = new Vector2Int((int)(positionWS.x * (texSize / (float)worldSize)), (int)(positionWS.z * (texSize / (float)worldSize)));

        clearTexture.SetPixel(texSize - texel.x, texSize - texel.y, Color.black);

        int halfSize = clearedAreaSize / 2;
        for (int x = texel.x - halfSize; x < texel.x + halfSize; x++)
        {
            for (int y = texel.y - halfSize; y < texel.y + halfSize; y++)
            {
                if (x >= 0 && y >= 0 && x < texSize && y < texSize
                    && Vector2.Distance(new Vector2Int(x, y), texel) < halfSize)
                {
                    clearTexture.SetPixel(texSize - x, texSize - y, Color.black);
                }
            }
        }

        clearTexture.Apply();

        fogOfWarRT.SetTexture("_ClearTexture", clearTexture);
    }
}
