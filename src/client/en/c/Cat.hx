package en.c;

class Cat extends en.Client {
    public function new(cid:Int, ?r) {
        super(cid, r);
        hei = 110;
        floating = false;
        spr.a.unsync();
        spr.setCenterRatio(0.5, 1);
        spr.a.registerStateAnim("monsterMaruWalk", 1, isWalking);
        spr.a.registerStateAnim("monsterMaruIdle", 0);
        spr.a.applyStateAnims();
    }
    override function initSprite() {
        spr = new mt.deepnight.slb.HSpriteBE(game.monstersSb0, Assets.monsters0, "monsterMaruIdle");
    }
    override function get_handY() return yy - hei * 0.35;
}
