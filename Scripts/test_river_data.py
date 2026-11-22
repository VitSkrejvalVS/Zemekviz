"""Synthetic geodesic and strict reach-stitching regression tests."""
import unittest
from prepare_river_maps import GEOD, midpoint, stitch
from validate_river_data import nearest_chainage

class RiverPreparationTests(unittest.TestCase):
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
