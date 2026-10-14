#pragma once

// Projeto do Supabase. A chave publicável só faz o que as políticas (RLS)
// liberam: ler a tabela releases, baixar do bucket público de instaladores e
// inserir em feedback.
namespace supabase {

inline constexpr auto kUrl = "https://jubhajgdwgkaogaoxoxf.supabase.co";
inline constexpr auto kPublishableKey = "sb_publishable_kaGT6RoVKMQs5DCE5_Flgg_xhDaj_Lc";

} // namespace supabase
