use godot::prelude::*;

/// A read-only copy-on-write view of Godot's baked collision grid.
#[derive(GodotClass)]
#[class(init, base=RefCounted)]
struct IslandSurface {
    heights: PackedFloat32Array,
    side: usize,
    half: f64,
    step: f64,
}

#[godot_api]
impl IslandSurface {
    #[func]
    fn configure(&mut self, heights: PackedFloat32Array, size: i32, half: f64, step: f64) -> bool {
        let side = size.max(0) as usize;
        if side < 2
            || side.checked_mul(side) != Some(heights.len())
            || !half.is_finite()
            || !step.is_finite()
            || step <= 0.0
        {
            return false;
        }
        self.heights = heights;
        self.side = side;
        self.half = half;
        self.step = step;
        true
    }

    #[func]
    fn height(&self, x: f64, z: f64) -> f64 {
        if self.side == 0 {
            return 0.0;
        }
        let cells = self.heights.as_slice();
        let fx = (x + self.half) / self.step;
        let fz = (-z + self.half) / self.step;
        let end = self.side - 1;
        let i = (fx.floor() as usize).min(end);
        let j = (fz.floor() as usize).min(end);
        let tx = (fx - i as f64).clamp(0.0, 1.0);
        let tz = (fz - j as f64).clamp(0.0, 1.0);
        let row = j * self.side;
        let next = (j + 1).min(end) * self.side;
        let right = (i + 1).min(end);
        let h10 = f64::from(cells[row + right]);
        let h01 = f64::from(cells[next + i]);
        // Match the collider's triangle diagonal and GDScript's double precision.
        if tx + tz <= 1.0 {
            let h00 = f64::from(cells[row + i]);
            h00 + (h10 - h00) * tx + (h01 - h00) * tz
        } else {
            let h11 = f64::from(cells[next + right]);
            (h01 + h10 - h11) + (h11 - h01) * tx + (h11 - h10) * tz
        }
    }

    /// Generate the two triangles under each exposed edge in one engine call.
    #[func]
    fn skirts(
        &self,
        edges: PackedVector3Array,
        origin: Vector3,
        sink: f64,
        tolerance: f64,
    ) -> PackedVector3Array {
        let beneath = |at: Vector3| {
            let p = at - origin;
            let y = f64::from(origin.y) + self.height(p.x.into(), p.z.into()) - sink;
            Vector3::new(at.x, y.min(at.y.into()) as f32, at.z)
        };
        let mut faces = Vec::with_capacity(edges.len() * 3);
        for &[a, b] in edges.as_slice().as_chunks::<2>().0 {
            let u = beneath(a);
            let v = beneath(b);
            let da = f64::from(a.y) - f64::from(u.y);
            let db = f64::from(b.y) - f64::from(v.y);
            if da.max(db) > tolerance + sink {
                faces.extend_from_slice(&[a, b, v, a, v, u]);
            }
        }
        PackedVector3Array::from(faces.as_slice())
    }
}

/// The island transforms and extents are fixed for the lifetime of a voyage.
#[derive(GodotClass)]
#[class(init, base=RefCounted)]
struct SailingDepth {
    islands: Vec<(Vector3, f64, Gd<IslandSurface>)>,
}

#[godot_api]
impl SailingDepth {
    #[func]
    fn add_island(&mut self, origin: Vector3, radius: f64, surface: Gd<IslandSurface>) {
        self.islands.push((origin, radius, surface));
    }

    #[func]
    fn sample(&self, point: Vector3) -> VarDictionary {
        let mut bottom = f64::NEG_INFINITY;
        let mut center = Vector3::ZERO;
        for (origin, radius, grid) in &self.islands {
            let p = point - *origin;
            if f64::from(Vector2::new(p.x, p.z).length()) > *radius {
                continue;
            }
            let y = f64::from(origin.y) + grid.bind().height(p.x.into(), p.z.into());
            if y > bottom {
                bottom = y;
                center = *origin;
            }
        }
        if bottom == f64::NEG_INFINITY {
            dict! { "found" => false }
        } else {
            dict! { "found" => true, "seabed_y" => bottom, "island_center" => center }
        }
    }
}
