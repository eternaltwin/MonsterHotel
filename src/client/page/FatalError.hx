package page;

#if (hl || heaps)
import h2d.Object;
import h2d.Graphics;
import h2d.Text;
#end

class FatalError {
    #if (hl || heaps)
    var wrapper : Object;
    #end

    public function new(title:String, msg:String, ?stack:String) {
        mh.platform.Log.println('[FatalError] $title: $msg');
        if (stack != null) mh.platform.Log.println(stack);

        if (Game.ME != null && !Game.ME.destroyed)
            Game.ME.destroy();

        if (SoundMan.ME != null)
            SoundMan.ME.destroy();

        #if (hl || heaps)
        if (Main.ME != null && Main.ME.scene != null) {
            var s2d = Main.ME.scene;
            wrapper = new Object(s2d);

            var bg = new Graphics(wrapper);
            bg.beginFill(0x9B0000, 0.85);
            bg.drawRect(0, 0, s2d.width, s2d.height);
            bg.endFill();

            var font = Assets.fontNormal != null ? Assets.fontNormal : mh.assets.AssetCatalog.getFont("normal");

            var tfTitle = new Text(font, wrapper);
            tfTitle.text = title;
            tfTitle.textColor = 0xFFFFFF;
            tfTitle.setScale(1.8);
            tfTitle.x = 20;
            tfTitle.y = 40;

            var tfMsg = new Text(font, wrapper);
            tfMsg.text = '"' + msg + '"';
            tfMsg.textColor = 0xFFF1C1;
            tfMsg.setScale(1.2);
            tfMsg.x = 20;
            tfMsg.y = 100;

            if (stack != null) {
                var tfStack = new Text(font, wrapper);
                tfStack.text = stack;
                tfStack.textColor = 0xCF5A5A;
                tfStack.setScale(0.8);
                tfStack.x = 20;
                tfStack.y = 160;
            }
        }
        #end
    }
}
