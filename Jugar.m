#import <AppKit/AppKit.h>

static void showError(NSString *message) {
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    [NSApp activateIgnoringOtherApps:YES];
    NSAlert *alert = [[NSAlert alloc] init];
    alert.alertStyle = NSAlertStyleCritical;
    alert.messageText = @"Gundam Battle Assault 2";
    alert.informativeText = message;
    [alert runModal];
}

int main(void) {
    @autoreleasepool {
        NSURL *root = NSBundle.mainBundle.bundleURL.URLByDeletingLastPathComponent;
        NSURL *runtime = [root URLByAppendingPathComponent:@"Runtime" isDirectory:YES];
        NSURL *discPath = [runtime URLByAppendingPathComponent:@"disc-path.txt"];
        NSString *selection = [NSString stringWithContentsOfURL:discPath encoding:NSUTF8StringEncoding error:NULL];
        NSURL *disc = selection.length > 0 && selection.isAbsolutePath ? [NSURL fileURLWithPath:selection] : nil;
        if (!disc || ![NSFileManager.defaultManager fileExistsAtPath:disc.path]) {
            [NSApplication sharedApplication];
            [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
            [NSApp activateIgnoringOtherApps:YES];
            NSOpenPanel *panel = [NSOpenPanel openPanel];
            panel.allowedFileTypes = @[@"cue"];
            panel.message = @"Selecciona el CUE original de Gundam Battle Assault 2 (USA).";
            if ([panel runModal] != NSModalResponseOK) return 0;
            disc = panel.URL;
            [disc.path writeToURL:discPath atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        }
        NSURL *binary = [runtime URLByAppendingPathComponent:@"Gundam_Battle_Assault_2"];
        NSURL *config = [runtime URLByAppendingPathComponent:@"game.toml"];
        NSURL *saves = [runtime URLByAppendingPathComponent:@"saves" isDirectory:YES];
        NSURL *logURL = [runtime URLByAppendingPathComponent:@"ultimo-arranque.log"];
        NSFileManager *files = NSFileManager.defaultManager;

        if (![files isExecutableFileAtPath:binary.path] ||
            ![files fileExistsAtPath:disc.path] ||
            ![files fileExistsAtPath:config.path]) {
            showError([NSString stringWithFormat:
                @"Faltan archivos del paquete. Mantén la app y Runtime en la misma carpeta.\n\n%@",
                root.path]);
            return 1;
        }

        NSError *error = nil;
        NSData *header = [@"Iniciando Gundam Battle Assault 2 en OpenGL.\n" dataUsingEncoding:NSUTF8StringEncoding];
        if (![header writeToURL:logURL options:NSDataWritingAtomic error:&error]) {
            showError(error.localizedDescription);
            return 1;
        }
        NSFileHandle *log = [NSFileHandle fileHandleForWritingToURL:logURL error:&error];
        if (!log) {
            showError(error.localizedDescription);
            return 1;
        }
        [log seekToEndOfFile];

        NSTask *game = [[NSTask alloc] init];
        game.executableURL = binary;
        game.currentDirectoryURL = runtime;
        game.arguments = @[@"--no-launcher", @"--renderer", @"opengl",
                           @"--game", config.path, @"--disc", disc.path,
                           @"--memcard-dir", saves.path];
        NSMutableDictionary *environment = NSProcessInfo.processInfo.environment.mutableCopy;
        environment[@"PSX_DEV_INPUT"] = @"1";
        game.environment = environment;
        game.standardOutput = log;
        game.standardError = log;
        if (![game launchAndReturnError:&error]) {
            NSString *message = [NSString stringWithFormat:@"No se pudo iniciar el ejecutable.\n%@\n\n%@",
                                 error.localizedDescription, logURL.path];
            [log writeData:[message dataUsingEncoding:NSUTF8StringEncoding]];
            [log closeFile];
            showError(message);
            return 1;
        }
        [game waitUntilExit];
        [log closeFile];
        if (game.terminationStatus != 0) {
            showError([NSString stringWithFormat:
                @"El juego terminó con código %d. Revisa el registro:\n%@", game.terminationStatus, logURL.path]);
        }
        return game.terminationStatus;
    }
}
