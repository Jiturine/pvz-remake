shader_type canvas_item;

#include "res://vanilla/entities/washed_out.gdshaderinc"

// multiply/add 可交换 → 合并为单值
// mix: 每层 color = mix(color, blend_mix[i], blend_mix[i].a)
//      即 glBlendFunc(SRC_ALPHA, ONE_MINUS_SRC_ALPHA)
uniform vec4 blend_multiply : source_color = vec4(1.0);
uniform vec4 blend_add : source_color = vec4(0.0);
uniform vec4 blend_texture_add : source_color = vec4(0.0);
uniform vec4 blend_mix_0 : source_color = vec4(0.0);
uniform vec4 blend_mix_1 : source_color = vec4(0.0);
uniform vec4 blend_mix_2 : source_color = vec4(0.0);
uniform vec4 blend_mix_3 : source_color = vec4(0.0);
uniform vec4 blend_mix_4 : source_color = vec4(0.0);
uniform vec4 blend_mix_5 : source_color = vec4(0.0);
uniform vec4 blend_mix_6 : source_color = vec4(0.0);
uniform vec4 blend_mix_7 : source_color = vec4(0.0);
// 裁剪属于贴图实例，不能放进各肢体共享的材质参数中。
instance uniform bool bottom_clip_enabled = false;
instance uniform float bottom_clip_global_y = 0.0;
// 颜色与裁剪独立控制，豁免颜色的贴图仍可共用同一材质参与裁剪。
instance uniform bool color_effect_enabled = true;
uniform float washed_out_strength : hint_range(0.0, 1.0) = 0.0;
uniform float washed_out_luminosity = 1.8;
uniform float washed_out_saturation = 0.2;

// COLOR 在 vertex 阶段包含 CanvasItem 的 modulate/self_modulate（含父节点调制）。
// fragment 自行采样 TEXTURE 时必须显式乘回，否则放置 Ghost 和淡出效果会失效。
varying vec4 canvas_item_modulate;
varying float canvas_global_y;

void vertex() {
	canvas_item_modulate = COLOR;
	// 每个 Sprite 使用自己的 MODEL_MATRIX，把顶点换算到共同的画布全局坐标。
	// 插值后的 Y 就是当前像素的全局 Y，因此裁切不依赖贴图 UV 或节点局部偏移。
	canvas_global_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	if (bottom_clip_enabled && canvas_global_y > bottom_clip_global_y) {
		discard;
	}
	vec4 tex = texture(TEXTURE, UV);

	// canvas_item 贴图是 premultiplied alpha，先还原为 straight
	float a = tex.a;
	vec3 straight = a > 0.001 ? tex.rgb / a : vec3(0.0);

	// 原版先缓存经过 FilterEffect 的源贴图，再执行角色调制、高亮和叠加绘制。
	// 因此模仿者滤镜必须位于其它 EffectLayer 颜色效果之前。
	vec3 color = straight;
	if (color_effect_enabled) {
		vec3 filtered = mix(straight, imitater_washed_out(straight, washed_out_luminosity, washed_out_saturation), washed_out_strength);
		color = filtered * blend_multiply.rgb + filtered * blend_texture_add.rgb + blend_add.rgb;

		// mix 逐层混合（blend_mix_*.rgb = 目标色, *.a = lerp t）
		color = mix(color, blend_mix_0.rgb, blend_mix_0.a);
		color = mix(color, blend_mix_1.rgb, blend_mix_1.a);
		color = mix(color, blend_mix_2.rgb, blend_mix_2.a);
		color = mix(color, blend_mix_3.rgb, blend_mix_3.a);
		color = mix(color, blend_mix_4.rgb, blend_mix_4.a);
		color = mix(color, blend_mix_5.rgb, blend_mix_5.a);
		color = mix(color, blend_mix_6.rgb, blend_mix_6.a);
		color = mix(color, blend_mix_7.rgb, blend_mix_7.a);
	}

	// 重新 premultiply 输出
	COLOR = vec4(color * a, a) * canvas_item_modulate;
}
