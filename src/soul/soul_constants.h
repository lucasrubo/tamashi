// Constantes da alma (paletas, orçamentos de partículas, tempos); iguais às do site.
#pragma once

namespace soul::constants {

inline constexpr int kCurrents = 5;
inline constexpr int kTrailN = 8;
inline constexpr float kAssemblyEnd = 8.6f;
inline constexpr float kFrameBottom = -2.0f, kFrameTop = 9.0f, kFrameMinWidth = 5.6f;
inline constexpr float kTintSettle = 4.3f, kTintHurry = 3.0f;

struct PaletteDef { const char *name; float hot[3], mid[3], cool[3]; };
inline constexpr PaletteDef kPalettes[] = {
    {"blue", {0.86f, 0.98f, 1.0f}, {0.1f, 0.72f, 1.0f}, {0.08f, 0.36f, 0.95f}},
    {"red", {1.0f, 0.86f, 0.72f}, {1.0f, 0.28f, 0.18f}, {0.55f, 0.04f, 0.08f}},
    {"purple", {1.0f, 0.86f, 1.0f}, {0.88f, 0.3f, 1.0f}, {0.4f, 0.08f, 0.75f}},
    {"white", {1.0f, 1.0f, 1.0f}, {0.72f, 0.9f, 1.0f}, {0.35f, 0.55f, 0.85f}},
    // Só no app: o laranja do Claude (#d97757) para a Tama no lugar do asterisco.
    // Mais âmbar que o vermelho: núcleo creme-amarelado e base cobre, sem o carmim.
    // No tamanho da pílula quase só o núcleo aparece: ele também é laranja.
    {"orange", {1.0f, 0.74f, 0.46f}, {0.98f, 0.52f, 0.26f}, {0.85f, 0.37f, 0.15f}},
};


struct FlightDef { float at, spread, durMin, durMax; };
inline constexpr FlightDef kFlight[5] = {
    {0.0f, 1.4f, 2.0f, 2.8f}, // core
    {1.4f, 1.0f, 2.0f, 2.6f}, // halo
    {2.0f, 2.4f, 2.0f, 2.8f}, // flame
    {4.0f, 1.6f, 2.2f, 3.0f}, // smoke
    {4.4f, 1.8f, 1.6f, 2.2f}, // ember
};
inline constexpr int kBudgetFull[5] = {16000, 1500, 46000, 14000, 350};
inline constexpr int kBudgetLite[5] = {6000, 600, 16000, 5000, 200};
inline constexpr float kDensityFull = 1.0f, kDensityLite = 2.8f;
inline constexpr int kBudgetTiny[5] = {2000, 200, 5300, 1650, 120};
inline constexpr float kDensityTiny = 13.0f; // calibrada na tela

} // namespace soul::constants
