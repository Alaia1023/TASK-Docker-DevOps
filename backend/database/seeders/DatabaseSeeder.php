<?php

namespace Database\Seeders;

use App\Models\User;
use App\Services\Domain;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

/** Fictional demonstration data only; never an account for an actual person. */
class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        if(app()->environment('production'))throw new \RuntimeException('Les comptes de démonstration ne doivent pas être créés en production.');
        if(User::where('email','client@task.test')->exists())return;
        DB::transaction(function(){
            $client=User::create(['name'=>'Camille Martin','email'=>'client@task.test','password'=>Hash::make('TaskDemo2026!'),'location'=>'Paris','bio'=>'Je cherche de l’aide pour mes projets du quotidien.','phone'=>null]);
            $worker=User::create(['name'=>'Alex Bernard','email'=>'worker@task.test','password'=>Hash::make('TaskDemo2026!'),'is_worker'=>true,'skills'=>'Bricolage, informatique, jardinage, cours','experience'=>'5 ans de projets associatifs et de services de proximité.','location'=>'Paris','bio'=>'Polyvalent et à l’écoute, je propose mon aide pour vos projets.']);
            $admin=User::create(['name'=>'Équipe TASK','email'=>'admin@task.test','password'=>Hash::make('TaskDemo2026!'),'location'=>'Paris','bio'=>'Nous vous accompagnons et veillons au bon déroulement des missions.']);
            $admin->forceFill(['is_admin'=>true])->save();
            $definitions=[
                ['Monter une bibliothèque','Assembler une bibliothèque en kit et fixer son dispositif anti-basculement. Outils de base disponibles.','Bricolage',85,'in_discussion'],
                ['Créer une page pour une association','Créer une petite page de présentation avec coordonnées et horaires. Les textes et photos seront fournis.','Informatique',250,'open'],
                ['Cours de mathématiques niveau lycée','Préparer une séance de deux heures pour revoir les fonctions et résoudre des exercices de terminale.','Cours',50,'assigned'],
                ['Entretenir une petite haie','Tailler une haie de six mètres et rassembler les déchets verts. Le matériel est à apporter.','Jardinage',120,'in_progress'],
                ['Relire un CV en anglais','Relire un CV de deux pages en anglais et proposer des corrections de formulation.','Langues',65,'completed'],
                ['Imaginer un logo pour un club','Proposer deux pistes graphiques simples pour le logo de notre club étudiant. Brouillon non publié.','Design',160,'draft'],
            ];
            $ids=[];
            foreach($definitions as $i=>[$title,$description,$category,$budget,$status]){
                $assigned=in_array($status,['assigned','in_progress','completed']);
                $id=DB::table('tasks')->insertGetId(['client_id'=>$client->id,'worker_id'=>$assigned?$worker->id:null,'title'=>$title,'description'=>$description,'category'=>$category,'budget'=>$budget,'location'=>'Paris','deadline'=>now()->addDays(7+$i)->toDateString(),'status'=>$status,'created_at'=>now()->subDays(5-$i),'updated_at'=>now()]);
                $ids[]=$id;
                if($assigned||$status==='in_discussion')DB::table('offers')->insert(['task_id'=>$id,'worker_id'=>$worker->id,'amount'=>$budget,'message'=>'Bonjour, je suis disponible pour cette mission. Échangeons sur les détails.','status'=>$assigned?'accepted':'pending','created_at'=>now()->subDays(2),'updated_at'=>now()]);
                if($assigned){
                    $cid=DB::table('conversations')->insertGetId(['task_id'=>$id,'client_id'=>$client->id,'worker_id'=>$worker->id,'created_at'=>now()->subDays(2),'updated_at'=>now()]);
                    DB::table('messages')->insert([
                        ['conversation_id'=>$cid,'sender_id'=>$client->id,'body'=>'Bonjour Alex, merci pour votre offre. Échangeons sur les détails de la mission.','created_at'=>now()->subHours(2),'updated_at'=>now()->subHours(2)],
                        ['conversation_id'=>$cid,'sender_id'=>$worker->id,'body'=>'Bonjour Camille, parfait. Je suis disponible pour en discuter.','created_at'=>now()->subHour(),'updated_at'=>now()->subHour()],
                    ]);
                }
            }
            foreach([
                ['Montage de meubles','Montage soigné de petits meubles en kit à votre domicile.','Bricolage',60],
                ['Aide informatique à domicile','Installation de logiciels, prise en main et conseils pour votre ordinateur personnel.','Informatique',45],
                ['Soutien scolaire en mathématiques','Une séance individuelle pour reprendre les notions et s’entraîner sur des exercices.','Cours',25],
                ['Petits travaux de jardinage','Entretien courant des plantes, désherbage et taille légère dans votre jardin.','Jardinage',55],
            ] as [$title,$description,$category,$price]){
                DB::table('services')->insert(['worker_id'=>$worker->id,'title'=>$title,'description'=>$description,'category'=>$category,'price'=>$price,'location'=>'Paris','views'=>0,'created_at'=>now(),'updated_at'=>now()]);
            }
            Domain::notify($client->id,'new_offer','Une candidature à examiner','Alex Bernard propose son aide pour monter la bibliothèque.','task',$ids[0]);
            Domain::notify($worker->id,'task_open','Une tâche disponible','Une association cherche une page de présentation.','task',$ids[1]);
            Domain::notify($worker->id,'task_completed','Mission terminée','Le CV en anglais est terminé : vous pouvez évaluer le client.','task',$ids[4]);
            Domain::notify($admin->id,'welcome','Espace de modération','Retrouvez ici les signalements et litiges à examiner.');
        });
    }
}
