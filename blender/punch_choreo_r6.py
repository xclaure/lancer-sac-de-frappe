# Chorégraphie R6 NATIVE (incluse par build_punch_anims.py) : poses écrites directement pour le rig R6
# (Torso, Head, bras et jambes d'un seul bloc). Repère du HumanoidRootPart, axes Roblox (X droite, Y haut,
# -Z devant). Au repos : Torso centré sur le HRP, épaules (pivots) à y 0,5, pieds à y -3, tête à y 1,5.
#   root = déplacement du Torso ; torso / head = rotations (pitch, yaw, roll en degrés) ;
#   R / L = point visé par le BOUT du bras (le poing) ; RF / LF = point visé par le bout de la jambe (le pied).
# Les poings restent SOUS le visage (y <= 0,8 en garde) : un bras R6 droit ne doit jamais traverser la tête.

def make6(root=(0, 0, 0), torso=(0, 0, 0), head=(0, 0, 0), R=None, L=None, RF=None, LF=None):
    torso_m = tr(root) @ rot(torso)
    T = {"Torso": R6[0][3].to_3x3().to_4x4().inverted() @ torso_m @ R6[0][3].to_3x3().to_4x4()}
    c0r = R6[1][3].to_3x3().to_4x4()
    T["Head"] = c0r.inverted() @ rot(head) @ c0r
    inv_t = torso_m.to_3x3().inverted()
    def aim(idx, target):
        c0, c1 = R6[idx][3], R6[idx][4]
        pivot = (torso_m @ c0).translation
        d = inv_t @ (Vector(target) - pivot)
        rest_end = (c0 @ c1.inverted() @ tr((0, -1, 0))).translation - c0.translation
        r = rest_end.normalized().rotation_difference(d.normalized()).to_matrix().to_4x4()
        cr = c0.to_3x3().to_4x4()
        return cr.inverted() @ r @ cr
    for idx, name, tgt in ((2, "Right Arm", R), (3, "Left Arm", L), (4, "Right Leg", RF), (5, "Left Leg", LF)):
        if tgt:
            T[name] = aim(idx, tgt)
    return T

G6 = -3.0  # sol : bout des jambes au repos
S_RF, S_LF = (0.75, G6, 0.75), (-0.65, G6, -0.8)

STANCE6 = make6(root=(0, -0.3, 0), torso=(-8, -28, 0), head=(6, 26, 0), R=(0.75, 0.35, -1.25), L=(-0.35, 0.6, -1.7), RF=S_RF, LF=S_LF)
BOUNCE6 = make6(root=(0.15, 0.05, 0), torso=(-5, -24, 5), head=(4, 22, -5), R=(0.8, 0.6, -1.15), L=(-0.3, 0.85, -1.6),
                RF=(0.75, G6 + 0.15, 0.75), LF=(-0.65, G6 + 0.1, -0.8))
SWAY6 = make6(root=(-0.2, -0.4, 0.05), torso=(-10, -34, -6), head=(8, 30, 6), R=(0.65, 0.25, -1.3), L=(-0.45, 0.5, -1.75), RF=S_RF, LF=S_LF)

LOOSE6 = make6(root=(0, 0, 0), R=(1.6, -1.5, 0), L=(-1.6, -1.5, 0), RF=(0.5, G6, 0), LF=(-0.5, G6, 0))
SHAKE6 = make6(root=(0.1, -0.4, 0), torso=(-10, 12, 12), head=(-10, -14, 20), R=(2.3, -0.2, 0.6), L=(-1.3, -1.4, -0.8),
               RF=(0.5, G6, 0), LF=(-0.5, G6, 0))
HOP6 = make6(root=(0, 0.8, 0), torso=(4, -6, -8), head=(10, 8, -14), R=(1.5, -1.3, -0.4), L=(-1.8, -0.9, 0.4),
             RF=(0.5, G6 + 0.7, 0.2), LF=(-0.5, G6 + 0.7, -0.2))
LAND6 = make6(root=(0, -0.7, 0), torso=(-20, 0, 0), head=(14, 0, 0), R=(1.3, -1.2, -0.9), L=(-1.3, -1.2, -0.9),
              RF=(0.6, G6, 0.1), LF=(-0.6, G6, -0.1))
TAP6 = make6(root=(0, -0.45, -0.1), torso=(-22, 0, 0), head=(16, 0, 0), R=(0.12, 0.2, -2.0), L=(-0.12, 0.2, -2.0),
             RF=(0.55, G6, 0), LF=(-0.55, G6, 0))
APART6 = make6(root=(0, -0.15, 0), torso=(-4, 0, 0), R=(1.2, 0.9, -1.5), L=(-1.2, 0.9, -1.5), RF=(0.55, G6, 0), LF=(-0.55, G6, 0))
NECKL6 = make6(root=(-0.1, -0.25, 0), torso=(-6, -10, -6), head=(18, -40, -36), R=(0.8, 0.5, -1.4), L=(-0.8, 0.5, -1.4),
               RF=(0.55, G6, 0), LF=(-0.55, G6, 0))
NECKR6 = make6(root=(0.1, -0.25, 0), torso=(-6, 10, 6), head=(-16, 38, 36), R=(0.8, 0.5, -1.4), L=(-0.8, 0.5, -1.4),
               RF=(0.55, G6, 0), LF=(-0.55, G6, 0))
STEP6 = make6(root=(0, -0.15, -0.3), torso=(-8, -18, 0), head=(4, 18, 0), R=(0.75, 0.4, -1.3), L=(-0.35, 0.6, -1.6),
              RF=(0.7, G6, 0.5), LF=(-0.6, G6 + 0.6, -0.6))

# jab : grand pas d'appel, bras gauche tendu vers le sac, épaule droite qui recule
JABL6 = make6(root=(0.05, -0.55, 0.25), torso=(-4, -40, 4), head=(10, 40, 0), R=(0.8, 0.4, -1.1), L=(-0.5, 0.3, -1.2), RF=S_RF, LF=S_LF)
JABH6 = make6(root=(-0.1, -0.5, -1.2), torso=(-14, -55, -8), head=(10, 52, -6), R=(0.8, 0.5, -2.0), L=(-0.1, 0.55, -3.3),
              RF=(0.75, G6, -0.1), LF=(-0.65, G6, -2.1))
JABO6 = make6(root=(-0.12, -0.52, -1.3), torso=(-16, -58, -9), head=(11, 54, -7), R=(0.8, 0.5, -2.05), L=(-0.12, 0.5, -3.45),
              RF=(0.75, G6, -0.1), LF=(-0.65, G6, -2.1))
JABB6 = make6(root=(0, -0.35, -0.6), torso=(-8, -28, 0), head=(6, 26, 0), R=(0.75, 0.35, -1.85), L=(-0.35, 0.6, -2.3),
              RF=(0.75, G6, 0.2), LF=(-0.65, G6, -1.4))
# cross : torsion complète, bras droit qui traverse jusqu'au sac, talon arrière qui décolle
CRL6 = make6(root=(0.2, -0.6, -0.3), torso=(-2, -55, -8), head=(8, 52, 0), R=(1.1, -0.1, -0.9), L=(-0.4, 0.7, -2.2),
             RF=(0.75, G6, 0.2), LF=(-0.65, G6, -1.4))
CRH6 = make6(root=(-0.1, -0.5, -1.5), torso=(-16, 40, 8), head=(10, -30, 0), R=(0.15, 0.25, -3.55), L=(-1.5, 0.25, -0.9),
             RF=(0.55, G6 + 0.35, -0.2), LF=(-0.65, G6, -2.3))
CRO6 = make6(root=(-0.14, -0.52, -1.6), torso=(-18, 50, 10), head=(11, -36, 0), R=(0.05, 0.2, -3.7), L=(-1.55, 0.2, -0.85),
             RF=(0.55, G6 + 0.35, -0.2), LF=(-0.65, G6, -2.3))
CRB6 = make6(root=(0, -0.35, -1.0), torso=(-8, -24, 0), head=(6, 22, 0), R=(0.75, 0.35, -2.25), L=(-0.35, 0.6, -2.7),
             RF=(0.75, G6, -0.1), LF=(-0.65, G6, -1.9))
# uppercut sauté
UPS6 = make6(root=(0.3, -1.2, -0.9), torso=(-28, -45, -18), head=(20, 40, 12), R=(1.1, -1.4, -1.6), L=(-0.4, 0.4, -2.4),
             RF=(0.75, G6, -0.1), LF=(-0.65, G6, -1.9))
UPH6 = make6(root=(0, 0.5, -1.4), torso=(14, 20, 14), head=(-16, -10, 0), R=(0.3, 2.6, -2.6), L=(-0.9, 0.2, -1.9),
             RF=(0.65, G6 + 0.5, -0.5), LF=(-0.6, G6 + 0.4, -2.0))
UPA6 = make6(root=(0, 2.3, -1.6), torso=(18, 30, 12), head=(-26, -10, 0), R=(0.3, 4.5, -2.0), L=(-1.0, 1.4, -1.6),
             RF=(0.55, 0.3, -1.3), LF=(-0.5, 0.0, -2.4))
UPP6 = make6(root=(0, 2.0, -1.7), torso=(14, 26, 8), head=(-22, -8, 0), R=(0.3, 4.2, -2.0), L=(-1.0, 1.2, -1.7),
             RF=(0.55, -0.1, -1.2), LF=(-0.5, -0.3, -2.4))
UPL6 = make6(root=(0, -0.9, -1.5), torso=(-24, -18, 0), head=(14, 18, 0), R=(0.8, -0.2, -2.4), L=(-0.5, 0.0, -2.8),
             RF=(0.75, G6, -0.6), LF=(-0.65, G6, -2.4))
UPE6 = make6(root=(0, -0.3, -1.25), torso=(-8, -28, 0), head=(6, 26, 0), R=(0.75, 0.35, -2.5), L=(-0.35, 0.6, -2.95),
             RF=(0.75, G6, -0.45), LF=(-0.65, G6, -2.05))
# charge : dos tourné, bras droit armé loin derrière, bras gauche qui vise le sac, tremblement
CH6 = make6(root=(0.3, -0.6, 0.7), torso=(10, -85, -8), head=(0, 80, 0), R=(1.6, 0.6, 1.9), L=(-0.3, 0.9, -1.9),
            RF=(1.0, G6, 1.4), LF=(-0.65, G6, -1.5))
CHB6 = make6(root=(0.34, -0.7, 0.76), torso=(12, -90, -10), head=(0, 84, 0), R=(1.65, 0.55, 2.0), L=(-0.28, 0.85, -1.95),
             RF=(1.0, G6, 1.4), LF=(-0.65, G6, -1.5))
# coup final : énorme fente, la torsion se libère, jambe arrière projetée, bras gauche ramené à la hanche
FL6 = make6(root=(0.35, -0.85, 1.0), torso=(14, -100, -12), head=(-2, 92, 0), R=(1.7, 0.3, 2.3), L=(-0.3, 0.8, -1.9),
            RF=(1.0, G6, 1.4), LF=(-0.65, G6, -1.5))
FH6 = make6(root=(0, -0.7, -2.2), torso=(-24, 55, 4), head=(14, -40, 0), R=(-0.05, 0.4, -4.25), L=(-1.5, -0.8, -1.2),
            RF=(0.6, G6 + 1.3, -0.3), LF=(-0.65, G6, -3.2))
FO6 = make6(root=(-0.05, -0.75, -2.35), torso=(-27, 68, 6), head=(16, -46, 0), R=(-0.2, 0.35, -4.4), L=(-1.55, -0.85, -1.1),
            RF=(0.55, G6 + 1.6, -0.1), LF=(-0.65, G6, -3.2))
FHL6 = make6(root=(0, -0.8, -2.2), torso=(-22, 60, 4), head=(12, -40, 0), R=(-0.05, 0.4, -4.25), L=(-1.5, -0.8, -1.2),
             RF=(0.6, G6 + 0.6, -0.5), LF=(-0.65, G6, -3.2))
RM6 = make6(root=(0, -0.25, -1.6), torso=(-6, 10, -8), head=(6, 10, 14), R=(1.4, -1.0, -1.8), L=(-1.4, -1.0, -1.9),
            RF=(0.6, G6, 0.2), LF=(-0.65, G6, -2.6))
RE6 = make6(root=(0, -0.3, -1.1), torso=(-8, -28, 0), head=(6, 26, 0), R=(0.75, 0.35, -2.35), L=(-0.35, 0.6, -2.8),
            RF=(0.75, G6, -0.3), LF=(-0.65, G6, -1.95))

# mêmes durées et instants d'impact que le jeu R15 (la chronologie du jeu est commune)
CLIPS6 = {
    "Prep": [(0, LOOSE6, None), (0.16, SHAKE6, "quad_inout"), (0.3, HOP6, "quint_out"), (0.42, LAND6, "quad_in"),
             (0.66, TAP6, "back_out"), (0.8, APART6, "quint_out"), (0.98, NECKL6, "quint_inout"), (1.16, NECKR6, "quint_inout"),
             (1.32, STEP6, "quint_inout"), (1.5, STANCE6, "back_out")],
    "Guard": [(0, STANCE6, None), (0.2, BOUNCE6, "quad_inout"), (0.4, SWAY6, "quad_inout"), (0.6, BOUNCE6, "quad_inout"),
              (0.8, STANCE6, "quad_inout")],
    "Jab": [(0, STANCE6, None), (0.2, JABL6, "quint_inout"), (0.27, JABH6, "back_out"), (0.34, JABO6, "quad_out"), (0.65, JABB6, "quint_inout")],
    "Cross": [(0, JABB6, None), (0.21, CRL6, "quint_inout"), (0.28, CRH6, "back_out"), (0.36, CRO6, "quad_out"), (0.75, CRB6, "quint_inout")],
    "Uppercut": [(0, CRB6, None), (0.28, UPS6, "quint_inout"), (0.36, UPH6, "back_out"), (0.6, UPA6, "quad_out"),
                 (0.82, UPP6, "quad_inout"), (1.06, UPL6, "quad_in"), (1.35, UPE6, "back_out")],
    "Charge": [(0, CH6, None), (0.3, CHB6, "quad_inout"), (0.42, CH6, "linear"), (0.5, CHB6, "linear"), (0.58, CH6, "linear"),
               (0.9, CHB6, "quad_inout"), (1.2, CH6, "quad_inout")],
    "Final": [(0, CH6, None), (0.32, FL6, "quint_inout"), (0.4, FH6, "back_out"), (0.56, FO6, "quad_out"), (1.4, FHL6, "quint_inout")],
    "Recover": [(0, FHL6, None), (0.45, RM6, "quint_inout"), (0.9, RE6, "back_out")],
}

# --- Clips R6 hors combat (bras seuls : les jambes continuent de marcher) ----------------------------------
# objet tenu : posé devant soi à (0, -0,55, -1,75) par ThrowClient ; les deux bras viennent le tenir
HOLD_A = make6(R=(0.45, -0.45, -1.55), L=(-0.45, -0.45, -1.55))
HOLD_B = make6(R=(0.45, -0.38, -1.58), L=(-0.45, -0.38, -1.58))
# curl d'haltères alterné (entraînement) : un bras monte au niveau de l'épaule pendant que l'autre descend
CURL_R = make6(R=(0.95, 0.75, -0.75), L=(-1.45, -1.45, -0.3))
CURL_L = make6(R=(1.45, -1.45, -0.3), L=(-0.95, 0.75, -0.75))
ARMS = {"Right Arm", "Left Arm"}
EXTRA6 = {
    "Hold": dict(length=2.2, loop=True, prio=2, parts=ARMS,
                 keys=[(0, HOLD_A, None), (1.1, HOLD_B, "quad_inout"), (2.2, HOLD_A, "quad_inout")]),
    "Training": dict(length=1.0, loop=True, prio=3, parts=ARMS,
                     keys=[(0, CURL_R, None), (0.5, CURL_L, "quad_inout"), (1.0, CURL_R, "quad_inout")]),
}

# course R6 (approche + locomotion « run ») : buste penché, balancier de bras ample, rebond, genoux hauts
def run_pose(side, phase):
    s = 1 if side == "R" else -1  # jambe droite devant si s = 1
    if phase == "contact":
        return make6(root=(0, -0.2, 0), torso=(-16, 6 * s, 0), head=(12, -6 * s, 0),
                     RF=(0.5, -2.55, -1.35 * s), LF=(-0.5, -2.35, 1.25 * s),
                     R=(1.35, -0.5, 1.05 * s), L=(-1.2, 0.5, -1.25 * s))
    return make6(root=(0, 0.22, 0), torso=(-18, 0, 0), head=(14, 0, 0),
                 RF=(0.5, -2.95 if s == 1 else -1.95, -0.1 if s == 1 else 0.75), LF=(-0.5, -1.95 if s == 1 else -2.95, 0.75 if s == 1 else -0.1),
                 R=(1.5, -0.9, 0.2), L=(-1.5, -0.9, 0.2))
RUN_R, RUN_RP, RUN_L, RUN_LP = run_pose("R", "contact"), run_pose("R", "pass"), run_pose("L", "contact"), run_pose("L", "pass")
EXTRA6["Run"] = dict(length=0.5, loop=True, prio=1, parts=None,
                     keys=[(0, RUN_R, None), (0.125, RUN_RP, "quad_out"), (0.25, RUN_L, "quad_in"), (0.375, RUN_LP, "quad_out"), (0.5, RUN_R, "quad_in")])
