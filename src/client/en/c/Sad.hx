package en.c;

class Sad extends en.Client {
    public function new(cid:Int, ?r) {
        super(cid, r);
        hei = 110;
        floating = false;
        spr.a.unsync();
        spr.setCenterRatio(0.5, 1);
        spr.a.registerStateAnim("monsterSadWalk", 2, isWalking);
        spr.a.registerStateAnim("monsterSadCry", 1, function() return sclient != null && !isWaiting() && sclient.getHappiness() < 0);
        spr.a.registerStateAnim("monsterSadIdle", 0);
        spr.a.applyStateAnims();
    }
    override function initSprite() {
        spr = new mt.deepnight.slb.HSpriteBE(game.monstersSb0, Assets.monsters0, "monsterSadIdle");
    }
    override function get_handY() return yy - hei * 0.35;
}
