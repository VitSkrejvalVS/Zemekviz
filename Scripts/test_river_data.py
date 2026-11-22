"""Synthetic geodesic and strict reach-stitching regression tests."""
import unittest
import hashlib
import json
from prepare_river_maps import GEOD, amazon_mainstem, editorial_mainstem, midpoint, stitch
from validate_river_data import nearest_chainage

class RiverPreparationTests(unittest.TestCase):
    def test_editorial_replay_clips_reverses_and_checks_approved_joins(self):
        feature=dict(source='test',record=dict(ne_id=1),paths=[[(0,0),(.01,0),(.02,0),(.03,0)]])
        reach=dict(source='test',featureID='1',pathIndex=0,startIndex=1,endIndex=2,
                   sha256=hashlib.sha256(json.dumps(feature['paths'][0],separators=(',',':')).encode()).hexdigest(),
                   reverse=True,maxJoinMeters=0)
        points,selected=editorial_mainstem([feature],dict(paths=[reach]))
        self.assertEqual(points,[(.02,0),(.01,0)])
        self.assertEqual(selected,[feature])
        continuation=dict(reach,startIndex=2,endIndex=3,reverse=False,maxJoinMeters=1200)
        points,_=editorial_mainstem([feature],dict(paths=[reach,continuation]))
        self.assertEqual(points,[(.02,0),(.01,0),(.02,0),(.03,0)])
        with self.assertRaises(ValueError):
            editorial_mainstem([feature],dict(paths=[reach,dict(continuation,maxJoinMeters=1000)]))
        with self.assertRaises(ValueError):
            editorial_mainstem([feature],dict(paths=[dict(reach,sha256='changed')]))
        with self.assertRaises(ValueError):
            editorial_mainstem([feature,feature],dict(paths=[reach]))
        with self.assertRaises(ValueError):
            editorial_mainstem([feature],dict(paths=[dict(reach,endIndex=99)]))

    def test_amazon_editorial_selection_preserves_main_channel_and_rejects_changed_input(self):
        start=(-73.48862304687499, -4.444854425005886)
        end=(-52.71176757812499, -1.5838192687558887)
        channel=[(start[0]+(end[0]-start[0])*i/674, start[1]+(end[1]-start[1])*i/674) for i in range(675)]
        features=[dict(record=dict(ne_id=1159116629),paths=[[(0,0),(1,0)]]),
                  dict(record=dict(ne_id=1159116655),paths=[[(2,0),(3,0)],channel])]
        self.assertEqual(amazon_mainstem(features),channel)
        with self.assertRaises(ValueError):amazon_mainstem(features[1:])
        channel[-1]=(0,0)
        with self.assertRaises(ValueError):amazon_mainstem(features)

    def test_distance_not_vertex_midpoint(self):
        point,total=midpoint([(0,0),(1,0),(4,0)])
        self.assertAlmostEqual(point[0],2,places=8)
        self.assertAlmostEqual(total,445277.963,places=2)
    def test_zigzag_uses_cumulative_geodesic_length(self):
        points=[(0,0),(0,1),(1,1),(1,4)]
        pin,total=midpoint(points)
        distance,fraction,independent=nearest_chainage(points,pin)
        self.assertLess(distance,0.001)
        self.assertAlmostEqual(fraction,.5,places=8)
        self.assertAlmostEqual(total,independent,places=6)
        self.assertGreater(pin[1],1)
    def test_dateline_midpoint_does_not_cross_greenwich(self):
        pin,_=midpoint([(179,10),(-179,10)])
        self.assertAlmostEqual(abs(pin[0]),180,places=7)
        self.assertGreater(pin[1],10)
    def test_ordered_stitching_retains_all_reaches(self):
        self.assertEqual(stitch([[(1,0),(2,0)],[(1,0),(0,0)]]),[(2,0),(1,0),(0,0)])
        with self.assertRaises(ValueError):stitch([[(0,0),(1,0)],[(2,0),(3,0)]])
        with self.assertRaises(ValueError):stitch([[(0,0),(1,0)],[(1,0),(2,0)],[(1,0),(1,1)]])
    def test_zero_length_rejected(self):
        with self.assertRaises(ValueError):midpoint([(0,0),(0,0)])

if __name__=='__main__':unittest.main()
