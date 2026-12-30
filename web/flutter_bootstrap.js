{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  onEntrypointLoaded: async engineInitializer => {
    try {
      const runner = await engineInitializer.initializeEngine();
      await runner.runApp();
    } catch (error) {
      showStartupError();
      console.error(error);
    }
  },
}).catch(error => {
  showStartupError();
  console.error(error);
});
