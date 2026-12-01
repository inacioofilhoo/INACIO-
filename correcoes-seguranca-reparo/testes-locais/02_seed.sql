begin; select set_config('rep.servidor','1',true);
insert into auth.users values ('00000000-0000-0000-0000-0000000000aa','Admin@Empresa.com'), ('00000000-0000-0000-0000-0000000000bb','usuario@empresa.com');
insert into rep_admins values ('admin@empresa.com');
insert into rep_estado(id, dados, em) values ('pecem', jsonb_build_object('cfg', '{}'::jsonb, 'reps',
  (select jsonb_agg(case
     when i = 1 then jsonb_build_object('id','r1','desc','cilindro','orcStatus','APROVADO','orcNum','100','orcValor','1.000,00','orcData','2026-11-01','orcPdf','')
     when i = 9 then jsonb_build_object('id','r9','desc','exemplo','exemplo',true)
     else jsonb_build_object('id','r'||i,'desc','peca '||i,'orcNum','','orcValor','') end order by i)
   from generate_series(1,10) i)), 'v1');
commit;
