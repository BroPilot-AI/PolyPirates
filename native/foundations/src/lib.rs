//! Geometry and depth queries. Godot owns the scene tree and physics bodies.
mod surface;
use godot::prelude::*;
use std::collections::HashSet;

struct PirateFoundations;

#[gdextension]
unsafe impl ExtensionLibrary for PirateFoundations {}

#[derive(GodotClass)]
#[class(init, base=RefCounted)]
struct FoundationGeometry {}

// Godot passes a single-precision step into double-precision snapping.
// Dividing in f32 creates an extra edge on Port Royal's second shop.
fn cell(v: Vector3) -> [i32; 3] {
    [v.x, v.y, v.z].map(|n| (f64::from(n) / f64::from(0.01_f32) + 0.5).floor() as i32)
}

fn lowest(vertices: &[Vector3]) -> f64 {
    vertices
        .iter()
        .map(|p| f64::from(p.y))
        .fold(f64::INFINITY, f64::min)
}

#[godot_api]
impl FoundationGeometry {
    #[func]
    fn floor_points(&self, faces: PackedVector3Array, stairs: bool) -> PackedVector3Array {
        let vertices = faces.as_slice();
        let low = lowest(vertices);
        let from = low + if stairs { 0.30 } else { 0.0 };
        let mut points = Vec::new();
        for &[a, b, c] in vertices.as_chunks::<3>().0 {
            let normal = (c - a).cross(b - a);
            let length = f64::from(normal.length());
            if length * 0.5 < 0.05 || f64::from(normal.y) / length < 0.75 {
                continue;
            }
            for point in [
                (a + b + c) / 3.0,
                (a * 4.0 + b + c) / 6.0,
                (a + b * 4.0 + c) / 6.0,
                (a + b + c * 4.0) / 6.0,
            ] {
                if (from..=low + 0.60).contains(&f64::from(point.y)) {
                    points.push(point);
                }
            }
        }
        PackedVector3Array::from(points.as_slice())
    }

    #[func]
    fn base_edges(&self, faces: PackedVector3Array) -> PackedVector3Array {
        let vertices = faces.as_slice();
        let top = lowest(vertices) + 0.45;
        let mut seen = HashSet::new();
        let mut edges = Vec::new();
        for &[a, b, c] in vertices.as_chunks::<3>().0 {
            for (start, end) in [(a, b), (b, c), (c, a)] {
                if f64::from(start.y.max(end.y)) > top {
                    continue;
                }
                let x = cell(start);
                let y = cell(end);
                // Deduplicate without changing winding or output order.
                if !seen.insert((x.min(y), x.max(y))) {
                    continue;
                }
                let delta = end - start;
                let pieces = (delta.length() / 0.5).ceil().max(1.0) as usize;
                for i in 0..pieces {
                    edges.push(start + delta * (i as f32 / pieces as f32));
                    edges.push(start + delta * ((i + 1) as f32 / pieces as f32));
                }
            }
        }
        PackedVector3Array::from(edges.as_slice())
    }
}
