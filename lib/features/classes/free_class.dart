import '../../data/data.dart';

/// Whether the one free visit of a new user is still to be had. A class the
/// club called off, or one that went by without them, does not use it up. A
/// place in line does.
bool freeClassLeft(GymState gym, String guestId) =>
    !gym.hadFreeVisit(guestId) && gym.bookingsOf(guestId).isEmpty;
