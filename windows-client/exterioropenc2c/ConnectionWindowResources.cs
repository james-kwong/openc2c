using System.Text;

namespace exterioropenc2c
{
    public static class ConnectionWindowResources
    {
        private const string YUV_IMAGE_SHADER_SOURCE = @"
Texture2D<float> luminanceChannel : register(t0);
Texture2D<float2> chrominanceChannel : register(t1);
SamplerState SampleType : register(s0);

static const float3x3 YUVtoRGBCoeffMatrix =
{
	1.164383f,  1.164383f, 1.164383f,
	0.000000f, -0.391762f, 2.017232f,
	1.596027f, -0.812968f, 0.000000f
};

struct vs_in {
    float2 position_local : POS;
    float2 tex : TEXCOORD0;
};

struct vs_out {
    float4 position_clip : SV_POSITION;
    float2 tex : TEXCOORD0;
};

vs_out vs_main(vs_in input) {
    vs_out output;
    output.position_clip = float4(input.position_local, 0.0, 1.0);
    output.tex = input.tex;
    return output;
}

float3 ConvertYUVtoRGB(float3 yuv) {
	yuv -= float3(0.062745f, 0.501960f, 0.501960f);
	yuv = mul(yuv, YUVtoRGBCoeffMatrix);

	return saturate(yuv);
}

float4 ps_main(vs_out input) : SV_TARGET {
//    return float4( 1.0, 0.5, 0.2, 1.0 );

//    float4 textureColor;
//    textureColor = shaderTexture.Sample(SampleType, input.tex);
//    return textureColor;

    float y = luminanceChannel.Sample(SampleType, input.tex);
    float2 uv = chrominanceChannel.Sample(SampleType, input.tex);
    return float4(ConvertYUVtoRGB(float3(y, uv)), 1.0f);
}
";

        public static readonly float[] VERTICES = new float[]
        {
            // Both are in (x, y) format

            // POSITION  TEXTURE
            1.0f,  1.0f, 1.0f, 0.0f,
            1.0f, -1.0f, 1.0f, 1.0f,
           -1.0f, -1.0f, 0.0f, 1.0f,
           -1.0f,  1.0f, 0.0f, 0.0f
        };

        public static readonly uint VERTEX_STRIDE = 4U * sizeof(float);

        public static readonly uint VERTEX_OFFSET = 0U;

        // Indices into VERTICES
        public static readonly uint[] INDICES = new uint[]
        {
            0, 1, 3,
            1, 2, 3
        };

        // Black background color
        public static readonly float[] BACKGROUND_COLOR = new float[]
        {
            0.0f, 0.0f, 0.0f, 1.0f
        };

        public static readonly byte[] YUV_IMAGE_SHADER_BYTES;

        static ConnectionWindowResources()
        {
            // Get an ASCII encoding that throws when a decoding error occurs instead of replacing the character silently
            // Cannot create a new ASCIIEncoding() then set the fallbacks or else an exception is thrown stating that the ReadOnly object cannot be changed
            Encoding encoding = Encoding.GetEncoding(Encoding.ASCII.CodePage, EncoderFallback.ExceptionFallback, DecoderFallback.ExceptionFallback);

            YUV_IMAGE_SHADER_BYTES = encoding.GetBytes(YUV_IMAGE_SHADER_SOURCE);
        }
    }
}
