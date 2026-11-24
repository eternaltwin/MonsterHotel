package mh.save;

class FutureSaveVersion extends haxe.Exception {}

/** Replace only a fully written, validated file; retain the previous valid generation. */
#if sys
class AtomicFile {
    public static function read(path:String, validate:String->Void):Null<String> {
        var found = false;
        var error:Dynamic = null;
        for (candidate in [path, path + ".bak"]) {
            if (!sys.FileSystem.exists(candidate)) continue;
            found = true;
            try {
                var content = sys.io.File.getContent(candidate);
                validate(content);
                return content;
            } catch (failure:Dynamic) {
                if (Std.isOfType(failure, FutureSaveVersion)) throw failure;
                error = failure;
            }
        }
        if (found) throw 'Cannot recover save $path: ' + Std.string(error);
        return null;
    }

    public static function write(path:String, content:String, validate:String->Void):Void {
        validate(content);
        var primaryValid = false;
        if (sys.FileSystem.exists(path)) {
            var previous = sys.io.File.getContent(path);
            try {
                validate(previous);
                primaryValid = true;
            } catch (failure:Dynamic) {
                if (Std.isOfType(failure, FutureSaveVersion)) throw failure;
            }
        }
        var directory = haxe.io.Path.directory(path);
        if (directory != "" && !sys.FileSystem.exists(directory)) sys.FileSystem.createDirectory(directory);
        var temporary = path + ".tmp";
        sys.io.File.saveContent(temporary, content);
        if (primaryValid) sys.io.File.copy(path, path + ".bak");
        // HL/Windows cannot rename onto an existing file. Keep both a backup and the
        // old primary until publication; a failure restores the old name.
        var previous = path + ".previous";
        var moved = false;
        if (sys.FileSystem.exists(path)) {
            if (sys.FileSystem.exists(previous)) sys.FileSystem.deleteFile(previous);
            sys.FileSystem.rename(path, previous);
            moved = true;
        }
        try {
            sys.FileSystem.rename(temporary, path);
        } catch (failure:Dynamic) {
            if (moved && !sys.FileSystem.exists(path)) sys.FileSystem.rename(previous, path);
            throw failure;
        }
        if (moved && sys.FileSystem.exists(previous)) {
            try sys.FileSystem.deleteFile(previous) catch (_:Dynamic) {} // The committed primary and .bak are intact.
        }
    }
}

#end
