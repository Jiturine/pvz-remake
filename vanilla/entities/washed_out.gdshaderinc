// 模仿者褪色滤镜：调整 HSL 亮度与饱和度，输入输出均为未预乘的 RGB。
float hue_to_rgb(float p, float q, float t) {
	if (t < 0.0) t += 1.0;
	if (t > 1.0) t -= 1.0;
	if (t < 1.0 / 6.0) return p + (q - p) * 6.0 * t;
	if (t < 1.0 / 2.0) return q;
	if (t < 2.0 / 3.0) return p + (q - p) * (2.0 / 3.0 - t) * 6.0;
	return p;
}

vec3 imitater_washed_out(vec3 color, float luminosity, float saturation_scale) {
	float max_value = max(color.r, max(color.g, color.b));
	float min_value = min(color.r, min(color.g, color.b));
	float lightness = (max_value + min_value) * 0.5;
	float delta = max_value - min_value;
	float hue = 0.0;
	float saturation = 0.0;
	if (delta > 0.00001) {
		saturation = delta / max(1.0 - abs(2.0 * lightness - 1.0), 0.00001);
		if (max_value == color.r) {
			hue = mod((color.g - color.b) / delta, 6.0);
		} else if (max_value == color.g) {
			hue = (color.b - color.r) / delta + 2.0;
		} else {
			hue = (color.r - color.g) / delta + 4.0;
		}
		hue /= 6.0;
		if (hue < 0.0) hue += 1.0;
	}
	// PvZ-Portable FilterEffectDoWashedOut：HSL 亮度 ×1.8，饱和度 ×0.2。
	lightness = clamp(lightness * luminosity, 0.0, 1.0);
	saturation *= saturation_scale;
	if (saturation <= 0.00001) return vec3(lightness);
	float q = lightness < 0.5
		? lightness * (1.0 + saturation)
		: lightness + saturation - lightness * saturation;
	float p = 2.0 * lightness - q;
	return vec3(
		hue_to_rgb(p, q, hue + 1.0 / 3.0),
		hue_to_rgb(p, q, hue),
		hue_to_rgb(p, q, hue - 1.0 / 3.0)
	);
}
