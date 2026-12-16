{{flutter_js}}
{{flutter_build_config}}

// Flutter service worker se nepoužívá (je zastaralý). Oznámení i spuštění
// bez internetu obstarává push_sw.js.
// Aplikace se vykreslí do #cookbook, který respektuje výřez displeje,
// systémovou lištu a klávesnici (viz index.html).
_flutter.loader.load({
  config: { hostElement: document.getElementById('cookbook') },
});
