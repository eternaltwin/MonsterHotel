package mt.device;

enum GameService {
	GooglePlayGames;
	AppleGameCenter;
}

class GameCenter {
	public static inline function isAvailable():Bool return false;
	public static inline function service():GameService return GooglePlayGames;
}
