{{flutter_js}}
{{flutter_build_config}}

// Motorul (main.dart.js + canvaskit, ~12 MB) se descarcă și se pregătește
// imediat, în paralel cu intrarea în cont și cu aducerea datelor. Aplicația
// însăși pornește doar după login (vezi portal_cont.js), când datele contului
// sunt deja în browser.
const motorGata = new Promise(function (gata, esec) {
  _flutter.loader.load({
    onEntrypointLoaded: async function (engineInitializer) {
      try {
        gata(await engineInitializer.initializeEngine());
      } catch (e) {
        esec(e);
      }
    },
  });
});

window.pornesteAplicatia = async function () {
  const appRunner = await motorGata;
  const ecran = document.getElementById('cont');
  if (ecran) ecran.hidden = true;
  await appRunner.runApp();
};
