#version 440
// Tatsu · Cinta de película flexible
// Dobla la cinta plana: centro grande y de frente, una curva suave en S
// a cada lado (los fotogramas se angostan al girar) y extremos pequeños y rectos.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;
layout(location = 1) out float shade;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float flatW;    // cinta plana (px)
    float flatH;
    float unit;     // px por unidad de diseño (pantalla = 680 unidades)
    float itemW;    // tamaño de la zona donde se dibuja
    float itemH;
    float grow;     // 0 = pequeña y recta · 1 = forma completa
};

// Tamaño (alto) según la distancia al centro, en unidades de diseño
float sizeAt(float s) {
    float a = max(0.0, abs(s) - 80.0) / 280.0;
    float full = 0.40 + 0.60 * exp(-pow(a, 1.6));
    return mix(0.40, full, grow);
}

// Escorzo: en la curva la cinta gira y los fotogramas se angostan
float foldAt(float s) {
    float d = (abs(s) - 400.0) / 210.0;
    return mix(1.0, 1.0 - 0.62 * exp(-d * d), grow);
}

void main() {
    uv = qt_MultiTexCoord0;
    float s = (uv.x * flatW - flatW / 2.0) / unit;
    float a = abs(s);

    // Posición horizontal: suma del ancho de la cinta desde el centro
    const int N = 64;
    float x = 0.0;
    float h = a / float(N);
    for (int i = 0; i < N; i++) {
        float m = (float(i) + 0.5) * h;
        x += sizeAt(m) * foldAt(m) * h;
    }

    float k = sizeAt(s);
    float y = -46.0 * (1.0 - k) / 0.6 * unit + (uv.y * flatH - flatH / 2.0) * k;
    shade = 1.0 - foldAt(s);

    vec4 p = vec4(itemW / 2.0 + sign(s) * x * unit, itemH / 2.0 + y, 0.0, 1.0);
    gl_Position = qt_Matrix * p;
}
