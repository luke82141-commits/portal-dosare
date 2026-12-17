{{flutter_js}}
{{flutter_build_config}}

// Aplicația pornește doar după login (vezi portal_cont.js), când datele
// contului sunt deja în browser.
window.pornesteAplicatia = function () {
  _flutter.loader.load({
    onEntrypointLoaded: async function (engineInitializer) {
      const appRunner = await engineInitializer.initializeEngine();
      const ecran = document.getElementById('cont');
      if (ecran) ecran.hidden = true;
      await appRunner.runApp();
    },
  });
};
