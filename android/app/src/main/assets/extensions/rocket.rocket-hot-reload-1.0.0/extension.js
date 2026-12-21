// @ts-check
// Browser extension host: intentionally no Node APIs, native modules or MCP.
const vscode = require('vscode');

let terminal;

function shellQuote(value) {
    return "'" + String(value).replace(/'/g, "'\\''") + "'";
}

function projectPrefix() {
    const folder = vscode.workspace.workspaceFolders?.[0];
    if (!folder) {
        vscode.window.showErrorMessage('Open an Android project folder first.');
        return null;
    }
    return 'cd ' + shellQuote(folder.uri.fsPath) + ' && ';
}

function run(command, title = 'Rocket Hot Reload') {
    const prefix = projectPrefix();
    if (!prefix) return;
    if (!terminal) terminal = vscode.window.createTerminal({ name: title, cwd: vscode.workspace.workspaceFolders[0].uri.fsPath });
    terminal.show();
    terminal.sendText(prefix + command, true);
}

async function askEndpoint(title, prompt) {
    const value = await vscode.window.showInputBox({
        title,
        prompt,
        placeHolder: '192.168.1.20:37123',
        validateInput: (input) => {
            const match = /^([A-Za-z0-9.-]+):(\d{1,5})$/.exec(input.trim());
            if (!match) return 'Use HOST:PORT, for example 192.168.1.20:37123';
            const port = Number(match[2]);
            if (port < 1 || port > 65535) return 'Port must be between 1 and 65535';
            return null;
        }
    });
    return value?.trim();
}

function activate(context) {
    const register = (id, callback) => context.subscriptions.push(vscode.commands.registerCommand(id, callback));

    register('rocket.hotReload.doctor', () => run(
        'printf "== Java ==\\n"; java -version 2>&1; printf "\\n== ADB ==\\n"; adb version; adb devices -l; printf "\\n== HotSwan ==\\n"; (hotswan --version || true); printf "\\n== Gradle ==\\n"; (./gradlew --version || true)',
        'Rocket Hot Reload : Doctor'
    ));
    register('rocket.hotReload.adbDevices', () => run('adb devices -l', 'Rocket Hot Reload : ADB'));
    register('rocket.hotReload.adbPair', async () => {
        const endpoint = await askEndpoint('Pair Wireless ADB', 'Enter the pairing address and pairing port shown by Android Wireless debugging.');
        if (endpoint) run('adb pair ' + shellQuote(endpoint), 'Rocket Hot Reload : ADB Pair');
    });
    register('rocket.hotReload.adbConnect', async () => {
        const endpoint = await askEndpoint('Connect Wireless ADB', 'Enter the separate IP address and connection port shown by Android Wireless debugging.');
        if (endpoint) run('adb connect ' + shellQuote(endpoint), 'Rocket Hot Reload : ADB Connect');
    });
    register('rocket.hotReload.hotswanSetup', () => run('hotswan setup --apply', 'Rocket Hot Reload : HotSwan Setup'));
    register('rocket.hotReload.hotswanRun', () => run('hotswan run', 'Rocket Hot Reload : HotSwan'));
    register('rocket.hotReload.hotswanReload', () => run('hotswan reload', 'Rocket Hot Reload : HotSwan'));
    register('rocket.hotReload.hotswanWatch', () => run('hotswan watch', 'Rocket Hot Reload : HotSwan'));
    register('rocket.hotReload.ytlogRun', async () => {
        const task = await vscode.window.showInputBox({
            title: 'ytlog Run Task',
            prompt: 'Enter the generated hotRun Gradle task for your app module.',
            value: ':app:hotRunDebug'
        });
        if (task?.trim()) {
            if (!/^:[A-Za-z0-9_:-]+$/.test(task.trim())) {
                vscode.window.showErrorMessage('Gradle task must use a project task path such as :app:hotRunDebug.');
                return;
            }
            run('./gradlew ' + task.trim() + ' --auto', 'Rocket Hot Reload : ytlog');
        }
    });
    register('rocket.hotReload.ytlogReload', async () => {
        const task = await vscode.window.showInputBox({
            title: 'ytlog Reload Task',
            prompt: 'Enter the generated reload Gradle task for your app module.',
            value: ':app:reload'
        });
        if (task?.trim()) {
            if (!/^:[A-Za-z0-9_:-]+$/.test(task.trim())) {
                vscode.window.showErrorMessage('Gradle task must use a project task path such as :app:reload.');
                return;
            }
            run('./gradlew ' + task.trim(), 'Rocket Hot Reload : ytlog');
        }
    });
}

function deactivate() {
    terminal = undefined;
}

module.exports = { activate, deactivate };
