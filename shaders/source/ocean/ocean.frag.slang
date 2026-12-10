#include "inc_ocean.slang"
#include "../inc_scene_data.slang"
#include "../../../../shaders/source/MasterPBR.slang"
struct PSInput
{
    float4 pos : SV_Position;
    bool frontFace : SV_IsFrontFace;
    [vk_location(0)]
    float3 worldPos;
    [vk_location(1)]
    float3 normal;
    [vk_location(2)]
    float3 outColor;
    [vk_location(3)]
    float2 outUV;
    [vk_location(4)]
    float4 misc; 
};

struct PSOutput
{
    [vk_location(0)]
    float4 out_frag_color : SV_Target0;
};

[[vk_binding(0, 1)]]
ConstantBuffer<SceneData> scene_data;
[[vk_binding(1, 1)]]
ConstantBuffer<OceanData> ocean_data;

static float3 DeepWaterColor = float3(0.005, 0.01, 0.04);
static float3 ShallowWaterColor = float3(0.0, 0.3, 0.4);
static float AbsorptionCoefficient = 0.50;
static float Min_Opacity = 0.4;
static float expectedWaveHeight = 2.0;

/*
    Engine assumes a z-up axis convention, reference the engine documentation for specifics
    This ocean will abide that convention.
*/
[shader("fragment")]
PSOutput main(PSInput input) : SV_Target
{

    PBR_Data data;
    float3 V = normalize(scene_data.camera_world_position - input.worldPos);
    PSOutput output;
    float3 normals = normalize(input.normal);
    data.fresnel_factor = max(dot(normals, V), 0.1);
    float NdotV = saturate(dot(normals, V));
    float normalizedHeight = input.misc.y / max(expectedWaveHeight, 0.001);
    // float waveHeightFactor = saturate(0.5 + 0.5 * input.misc.y / expectedWaveHeight);
    float waveHeightFactor = 0.5 + 0.5 * (normalizedHeight / (1.0 + abs(normalizedHeight)));
    float finalDepth = (1.0 - waveHeightFactor) / max(NdotV, 0.1);
    float visibility = exp(-AbsorptionCoefficient * finalDepth);
    float3 waterColor = lerp(DeepWaterColor, ShallowWaterColor, visibility);
    // float alpha = lerp(1.0, 0.7, waveHeightFactor);

    
    float2 uv = input.outUV;
    float time = ocean_data.time;
    data.F = fresnelSchlick(data.fresnel_factor, data.f0);
    data.albedo = float4(0.0, 0.0, 0.0, 0.0);
    data.emission = waterColor;
    data.f0 = getF0(Material_Type.Water);
    data.f = maxMAX(data.F); 
    data.subsurface_scattering = float3(0.0, 0.8, 0.6);
    data.roughness = 0.02;
    data.ambient_occlusion = 1.0;
    data.metallic = 0.0;

    output.out_frag_color = calculate_pbr(data, input.normal, input.worldPos, scene_data.camera_world_position);
    // output.out_frag_color.a = max(data.f, Min_Opacity);
    output.out_frag_color.a = .5;
    return output; 
}

