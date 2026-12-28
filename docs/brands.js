export const BRANDS = [
  ["DeepSeek",/^(deepseek|mai-ds-)/,"深度求索 深度求索大模型"],
  ["阿里 · 千问",/^(qwen|qvq|qwq|tongyi-)/,"通义千问 阿里云 百炼 qwen"],
  ["Kimi",/^(kimi|moonshot)/,"月之暗面 moonshot"],
  ["豆包",/^doubao-/,"字节跳动 火山方舟"],
  ["智谱 GLM",/^(glm-|chatglm)/,"智谱清言"],
  ["OpenAI",/^(gpt-|net-gpt|chatgpt|chat-latest|o[134](?:-|$)|codex-)/,"gpt chatgpt"],
  ["Claude",/^claude/,"anthropic"],
  ["Gemini",/^gemini/,"谷歌 google"],
  ["Grok",/^grok/,"xai"],
  ["MiniMax",/^minimax/,"海螺"],
  ["小米 MiMo",/^mimo-/,"小米"],
  ["Llama",/^llama/,"meta"]
];
export const OTHER = "其他";
export const NON_CHAT = /embedding|rerank|image|banana|dall-?e|transcribe|(?:^|-)(tts|asr|video|audio|realtime|livetranslate|mt|file_upload|gizmo)(-|$)|seedance|seedream|seededit|hailuo|voice-|instruct-0914|kling-|suno-/i;
export function classify(id) {
  const parts = id.toLowerCase().split("/");
  const match = BRANDS.find(([,rule])=>parts.some(part=>rule.test(part)));
  return match?.[0] || OTHER;
}
