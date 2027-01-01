"""Puts a human into a pose: bones turn, arms and legs reach for a place, fingers close until they touch what they hold.

Every bone has one turn in the world, away from how the body stands in the data. Its points go with it. Only numpy.
"""
import numpy as np

from human import FINGERS, about, turned_to, unit

FLEX = {"thumb": (45, 60, 75), "index": (88, 105, 70), "middle": (90, 108, 70), "ring": (92, 108, 70), "pinky": (92, 105, 70)}


def _part(turn, share):
    """A share of a turn."""
    angle = np.arccos(np.clip((np.trace(turn) - 1) / 2, -1, 1))
    if angle < 1e-6:
        return np.eye(3)
    v = np.array([turn[2, 1] - turn[1, 2], turn[0, 2] - turn[2, 0], turn[1, 0] - turn[0, 1]])
    if np.linalg.norm(v) < 1e-6:  # half a turn: any column of turn + 1 lies along the axis
        v = (turn + np.eye(3))[:, np.argmax(np.diag(turn))]
    return about(v, angle * share)


class Pose:
    def __init__(self, human):
        self.h = human
        self.order = human.order()
        self.turn = {name: np.eye(3) for name in self.order}  # in the world
        self.head = {name: human.joints[name][0].copy() for name in self.order}
        self.twist = {"l": 0.0, "r": 0.0}  # radians that the wrist is turned against the elbow
        self.curl = {}
        self.hands = {side: self._hand_axes(side) for side in "lr"}

    # --- Bones ---------------------------------------------------------------------------------------------

    def place(self, name, p):
        """Where a place of the standing body goes with a bone."""
        return (np.asarray(p, float) - self.h.joints[name][0]) @ self.turn[name].T + self.head[name]

    def settle(self, below=None):
        """Every bone hangs on its parent again."""
        for name in self.order:
            on = self.h.parents[name]
            if on:
                self.head[name] = self.place(on, self.h.joints[name][0])

    def set(self, name, turn):
        """Turn a bone, and all that hangs on it goes along."""
        by = turn @ self.turn[name].T
        self.turn[name] = turn
        moved = {name}
        for one in self.order:
            if self.h.parents[one] in moved:
                moved.add(one)
                self.turn[one] = by @ self.turn[one]
        self.settle()

    def bend(self, name, axis, degrees):
        self.set(name, about(axis, np.radians(degrees)) @ self.turn[name])

    def reach(self, first, second, end, to, elbow):
        """Two bones bend so that the third begins at `to`, with the joint between them pointing towards `elbow`."""
        a = np.linalg.norm(self.h.joints[second][0] - self.h.joints[first][0])
        b = np.linalg.norm(self.h.joints[end][0] - self.h.joints[second][0])
        root, to = self.head[first], np.asarray(to, float)
        far = np.linalg.norm(to - root)
        d = np.clip(far, abs(a - b) + 1e-4, (a + b) * 0.9995)
        way = unit(to - root)
        side = np.asarray(elbow, float) - root
        side = unit(side - way * (side @ way))
        along = (a * a + d * d - b * b) / (2 * d)
        joint = root + way * along + side * np.sqrt(max(a * a - along * along, 0))
        for bone, start, stop in ((first, root, joint), (second, joint, root + way * d)):
            next_one = second if bone == first else end
            self.set(bone, turned_to(self.turn[bone] @ (self.h.joints[next_one][0] - self.h.joints[bone][0]), stop - start) @ self.turn[bone])
        return max(far - (a + b), 0.0)

    def part_way(self, share):
        """The same body, so far on its way from standing (0) to this pose (1)."""
        made = Pose(self.h)
        for name in self.order:
            made.turn[name] = _part(self.turn[name], share)
        made.head["Root"] = self.h.joints["Root"][0] * (1 - share) + self.head["Root"] * share
        made.twist = {side: angle * share for side, angle in self.twist.items()}
        made.settle()
        return made

    # --- Hands ---------------------------------------------------------------------------------------------

    def _hand_axes(self, side):
        """Of the standing body: towards the fingers, out of the palm, and towards the thumb, as rows. And the middle of the grip."""
        j = self.h.joints
        wrist = j["hand_" + side][0]
        knuckles = np.array([j[f"{one}_01_{side}"][0] for one in FINGERS[1:]])
        ahead = unit(knuckles[1:3].mean(0) - wrist)
        across = knuckles[0] - knuckles[3]
        thumb = unit(across - ahead * (across @ ahead))
        palm = np.cross(ahead, thumb) if side == "l" else np.cross(thumb, ahead)
        if palm @ (j["index_03_" + side][1] - knuckles[0]) < 0:  # the fingers hang towards the palm
            palm = -palm
        return {"axes": np.array([ahead, palm, thumb]), "wrist": wrist, "knuckles": knuckles}

    def grip(self, side, at, ahead, palm, elbow, deep=0.022, along=0.86):
        """Bring the hand to a place: `at` lies in the grip, `ahead` is where the hand points and `palm` where its palm looks."""
        one = self.hands[side]
        ahead = unit(ahead)
        palm = unit(np.asarray(palm, float) - ahead * (np.asarray(palm, float) @ ahead))
        thumb = np.cross(palm, ahead) if np.cross(one["axes"][1], one["axes"][0]) @ one["axes"][2] > 0 else np.cross(ahead, palm)
        turn = np.array([ahead, palm, thumb]).T @ one["axes"]
        far = (one["knuckles"].mean(0) - one["wrist"]) @ one["axes"][0] * along
        inside = one["wrist"] + one["axes"][0] * far + one["axes"][1] * deep + one["axes"][2] * ((one["knuckles"].mean(0) - one["wrist"]) @ one["axes"][2])
        wrist = np.asarray(at, float) - turn @ (inside - one["wrist"])
        short = self.reach("upperarm_" + side, "lowerarm_" + side, "hand_" + side, wrist, elbow)
        self.set("hand_" + side, turn)
        self._share_twist(side)
        return short

    def _share_twist(self, side):
        lower = self.turn["lowerarm_" + side]
        way = unit(self.head["hand_" + side] - self.head["lowerarm_" + side])
        by = self.turn["hand_" + side] @ lower.T
        # The part of the hand's turn that goes round the forearm
        v = np.array([by[2, 1] - by[1, 2], by[0, 2] - by[2, 0], by[1, 0] - by[0, 1]])
        w = np.sqrt(max(1 + np.trace(by), 1e-9)) / 2
        self.twist[side] = 2 * np.arctan2((v / (4 * w)) @ way, w)

    def finger(self, side, name, angles, spread=0.0):
        """Bend one finger: degrees at its three joints, and how far it leans towards the thumb."""
        self.curl[side, name] = (*angles, spread)
        axes, base = self.hands[side]["axes"], self.turn["hand_" + side]
        turn = base
        for k, angle in enumerate(angles):
            bone = f"{name}_0{k + 1}_{side}"
            if name == "thumb":
                axis = self._thumb_axis(side, k)
            else:
                axis = np.cross(axes[0], axes[1])
            local = about(axis, np.radians(angle))
            if k == 0:
                local = local @ about(np.cross(axes[0], axes[2]), np.radians(spread))
            turn = turn @ local
            self.turn[bone] = turn
        self.settle()

    def _thumb_axis(self, side, k):
        """The thumb swings in front of the palm first, then closes towards the fingers."""
        axes = self.hands[side]["axes"]
        j = self.h.joints
        way = unit(j["thumb_03_" + side][1] - j["thumb_02_" + side][0])
        if k == 0:
            return unit(np.cross(axes[2], axes[1]))
        across = -axes[2] + axes[1] * 0.45
        return unit(np.cross(way, across - way * (across @ way)))

    def lay_thumb(self, side, inside, along):
        """The thumb lies on what the hand holds and points `along` it, as near as its joints let it. What touches is its skin,
        not its bones."""
        j, base, start = self.h.joints, self.turn["hand_" + side], self.head[f"thumb_01_{side}"]
        bones = [f"thumb_0{k}_{side}" for k in (1, 2, 3)]
        long = [j[bones[1]][0] - j[bones[0]][0], j[bones[2]][0] - j[bones[1]][0], j[bones[2]][1] - j[bones[2]][0]]
        hinge, along = [self._thumb_axis(side, k) for k in (1, 2)], unit(np.asarray(along, float))

        skin = [self.h.points[self._own_points(side, "thumb", (k,))] - j[bones[k - 1]][0] for k in (2, 3)]

        def turns(x):
            far = np.linalg.norm(x[:3])
            one = base @ about(x[:3] / max(far, 1e-9), far)
            two = one @ about(hinge[0], x[3])
            return one, two, two @ about(hinge[1], x[4])

        def cost(x):
            t = turns(x)
            joint = start + t[0] @ long[0]
            last = joint + t[1] @ long[1]
            end = last + t[2] @ long[2]
            near = inside(joint + skin[0] @ t[1].T).min(), inside(last + skin[1] @ t[2].T).min()
            into = np.minimum(np.array(near) + 0.0008, 0)  # flesh gives way a little
            bent = np.array([max(-0.15 - x[3], 0, x[3] - 0.9), max(-0.25 - x[4], 0, x[4] - 1.0), max(np.linalg.norm(x[:3]) - 0.85, 0)])
            return (into**2).sum() * 4e4 + max(near[1], 0)**2 * 1e4 + max(near[0] - 0.004, 0)**2 * 2e3 + 0.30 * (1 - unit(end - joint) @ along) + 0.01 * (x**2).sum() + 20 * (bent**2).sum()

        best, least = None, np.inf
        luck = np.random.default_rng(5)
        for x in [np.zeros(5), *luck.uniform(-0.6, 0.6, (14, 5))]:
            now, step = cost(x), 0.25
            while step > 0.003:
                tried = x + luck.normal(0, step, (12, 5))
                costs = [cost(one) for one in tried]
                k = int(np.argmin(costs))
                if costs[k] < now:
                    x, now = tried[k], costs[k]
                else:
                    step *= 0.7
            if now < least:
                best, least = x, now
        for bone, turn in zip(bones, turns(best)):
            self.turn[bone] = turn
        self.curl[side, "thumb"] = (*np.degrees([np.linalg.norm(best[:3]), *best[3:]]), 0)
        self.settle()
        own = self._own_points(side, "thumb", (2, 3))
        print(f"THUMB {side} cost {least:.3f}, skin {inside(self.points(own)).min() * 1000:.1f} mm from what it lies on")

    def close(self, side, inside, names=FINGERS[1:], start=(4, 6, 4), most=None, spread=None, soft=0.0012, step=2.0):
        """Fingers close joint by joint until they touch. `inside(points)` is how far places are from the surface held."""
        for name in names:
            angles, limit = list(start), FLEX[name] if most is None else most
            lean = (spread or {}).get(name, 0.0)
            for k in range(3):
                own = self._own_points(side, name, range(k + 1, 4))
                while angles[k] < limit[k]:
                    angles[k] += step
                    self.finger(side, name, angles, lean)
                    if inside(self.points(own)).min() < -soft * (1.0, 1.4, 1.9)[k]:  # the ends are pressed on hardest
                        angles[k] -= step
                        break
            self.finger(side, name, angles, lean)
        return {name: self.curl[side, name] for name in names}

    def _own_points(self, side, name, parts):
        share = sum(self.h.weights[f"{name}_0{k}_{side}"] for k in parts)
        return np.flatnonzero(share > 0.6)

    # --- Skin ----------------------------------------------------------------------------------------------

    def points(self, some=None, places=None, weights=None):
        """The skin in this pose, or some points of it. Other places can go along with weights of their own."""
        rest = self.h.points if places is None else places
        weights = weights or self.h.weights
        some = np.arange(len(rest)) if some is None else some
        rest, out = rest[some], np.zeros((len(some), 3))
        for name in self.order:
            share = weights[name][some]
            touched = share > 0
            if not touched.any():
                continue
            here = rest[touched]
            if name[:-2] == "lowerarm" and self.twist[name[-1]]:
                here = self._twisted(name[-1], here)
            out[touched] += share[touched, None] * self.place(name, here)
        return out

    def _twisted(self, side, points):
        """The skin of the forearm turns more and more towards the wrist."""
        a, b = self.h.joints["lowerarm_" + side][0], self.h.joints["hand_" + side][0]
        way = unit(b - a)
        t = np.clip((points - a) @ way / np.linalg.norm(b - a), 0, 1)
        angle = self.twist[side] * t * t * (3 - 2 * t)
        far = points - a
        c, s = np.cos(angle)[:, None], np.sin(angle)[:, None]
        return a + far * c + np.cross(way, far) * s + way * (far @ way)[:, None] * (1 - c)
