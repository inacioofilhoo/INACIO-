CREATE OR REPLACE FUNCTION public.rep_proteger_decisao()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp
AS $function$
DECLARE
  v_campos constant text[] := ARRAY['orcStatus','orcAprov','orcPor','orcDecPor','orcDecEm','orcMotivo','orcMotivoObs','orcRespId','orcRetornadoEm','orcRetornadoPor','orcRetornoMotivo','estoqueQtd','estoqueEm','estoquePor','compraAndamento','compraQtd','compraPrev'];
  v_antigos jsonb := '[]'::jsonb; v_reparos jsonb := '[]'::jsonb; v_reparo jsonb; v_anterior jsonb; v_campo text;
BEGIN
  IF current_setting('rep.servidor', true) = '1' THEN RETURN NEW; END IF;
  IF EXISTS (SELECT 1 FROM auth.users u JOIN public.rep_admins a ON lower(a.email) = lower(u.email) WHERE u.id = auth.uid()) THEN RETURN NEW; END IF;
  IF jsonb_typeof(NEW.dados -> 'reps') IS DISTINCT FROM 'array' THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' THEN IF jsonb_typeof(OLD.dados -> 'reps') = 'array' THEN v_antigos := OLD.dados -> 'reps'; END IF; END IF;
  FOR v_reparo IN SELECT t.elem FROM jsonb_array_elements(NEW.dados -> 'reps') WITH ORDINALITY AS t(elem, ord) ORDER BY t.ord LOOP
    IF jsonb_typeof(v_reparo) = 'object' THEN
      SELECT t.elem INTO v_anterior FROM jsonb_array_elements(v_antigos) WITH ORDINALITY AS t(elem, ord) WHERE t.elem ->> 'id' = v_reparo ->> 'id' ORDER BY t.ord LIMIT 1;
      v_reparo := v_reparo - v_campos;
      IF v_anterior IS NOT NULL THEN
        FOREACH v_campo IN ARRAY v_campos LOOP
          IF v_anterior ? v_campo THEN v_reparo := jsonb_set(v_reparo, ARRAY[v_campo], v_anterior -> v_campo); END IF;
        END LOOP;
      END IF;
    END IF;
    v_reparos := v_reparos || jsonb_build_array(v_reparo);
  END LOOP;
  NEW.dados := jsonb_set(NEW.dados, ARRAY['reps'], v_reparos, false);
  RETURN NEW;
END $function$;
REVOKE ALL ON FUNCTION public.rep_proteger_decisao() FROM public, anon, authenticated;
CREATE TRIGGER rep_estado_proteger_decisao BEFORE UPDATE OR INSERT ON public.rep_estado FOR EACH ROW EXECUTE FUNCTION public.rep_proteger_decisao();
