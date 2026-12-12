/// ऐप का बिल्ड नंबर – GitHub Actions बिल्ड के समय डालता है (build-N वाला N)।
/// "ज़रूरी अपडेट" इसी से तय होता है।
const int appBuild = int.fromEnvironment('APP_BUILD', defaultValue: 0);
// build retry
