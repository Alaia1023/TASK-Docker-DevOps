# Contrat API — TASK

Base URL `http://127.0.0.1:8000/api`. JSON UTF-8, Accept application/json.
Bearer Sanctum token after login. Dates ISO8601. Amounts decimal EUR.
Successful single resource/action: `{ "data": object }`; collection `{ "data": [...] }` (no pagination in demo; bounded limit 100). Auth: `{ "data": { "token": "...", "user": {...} } }`.
Validation failures 422 `{message,errors}`; auth401, forbidden403, conflicts409, missing404.
User: id,name,email,phone,is_worker,is_admin,skills,experience,bio,location,avatar_url,portfolio_url,theme,rating_average,rating_count,risk_score. No password/hash/token serialized. Worker activation is explicit PATCH me with is_worker true + skills,bio. Cannot grant admin through profile/auth payloads.

## Identity
- POST /auth/register {name,email,phone?,password,password_confirmation,is_worker?,skills?,bio?,experience?,location?}; token+user201
- POST /auth/login {email,password}; token+user200
- GET /me; user
- PATCH /me {name?,phone?,is_worker?,skills?,experience?,bio?,location?,avatar_url?,portfolio_url?,theme?}; user
- POST /me/avatar multipart image (JPEG/PNG/WebP max2MB); user with avatar_url
- POST /auth/logout; revoke current token, data {message}
- GET /workers?search=&location=; user collection (public fields only)

## Tasks
Task: id,client_id,worker_id?,title,description,category,budget,location,deadline,status,client(user public),worker?,offers_count,is_favorite,created_at. States draft/open/in_discussion/assigned/in_progress/completed/reviewed/cancelled/disputed.
- GET /tasks?search=&category=&location=&min_budget=&max_budget=&mine=1&status=&favorites=1; task collection. Others' drafts invisible. mine includes owned and worker-selected tasks.
- POST /tasks {title,description,category,budget,location,deadline,status:draft|open}; task201
- GET /tasks/{id}; task with offers accessible to owner (own offer for worker), my_offer,conversation_id?,cancellation? (id,requested_by,status),reviews[]
- PATCH /tasks/{id} same editable fields; owner only before assignment
- DELETE /tasks/{id}; owner draft/open only
- POST /tasks/{id}/offers {amount,message}; offer201, worker only not own task, unique active application
- DELETE /offers/{id}; own pending offer only; selected worker uses cancellation flow
- POST /offers/{id}/accept; task owner; atomic select exactly one worker, reject other offers, create conversation, task assigned. response {task,conversation_id}
- POST /tasks/{id}/start; owner or selected worker; assigned -> in_progress
- POST /tasks/{id}/complete; owner only; in_progress -> completed
- POST /tasks/{id}/cancel {reason}; open/draft owner direct cancelled; assigned/in_progress participant creates cancellation request {id,task_id,requested_by,status:pending}
- POST /cancellations/{id}/respond {accept:boolean}; other participant; accept -> cancelled, reject -> dispute + task disputed
- POST /tasks/{id}/disputes {reason}; participant after assignment; dispute
- POST /tasks/{id}/reviews {rating:1..5,comment?}; participant only completed/reviewed; unique per author/task, automatically reviewed
- POST /tasks/{id}/reopen; owner only for cancelled/completed/reviewed, returns NEW copied task201 with status draft and no selected worker/offers/chat/reviews. The historical closed task remains unchanged. Deadline is preserved when at least 7 days away, otherwise moved to today+7 days. The client can edit and publish the copy with PATCH /tasks/{new_id}.
- POST /favorites {type:task|service,id}; data {is_favorite:boolean}; toggle

Offer: id,task_id,worker_id,amount,message,status:pending|accepted|rejected|withdrawn,worker(public),created_at.

## Marketplace
Service: id,worker_id,title,description,category,price,location,views,worker(public),is_favorite,created_at.
- GET /services?search=&category=&location=&mine=1&favorites=1
- POST /services {title,description,category,price,location}; worker only
- GET /services/{id}; increments views for non-owner
- PATCH/DELETE /services/{id}; owner only
- POST /services/{id}/interests {message?}; client other than owner; interest
- GET /interests; incoming+outgoing with service and requester, conversation_id?
- POST /interests/{id}/respond {accept:boolean}; service owner only, acceptance creates chat; response {interest,conversation_id?}

## Communication
Conversation: id,task_id?,service_id?,title,other_user(public),last_message?,updated_at.
- GET /conversations; participant only
- GET /conversations/{id}/messages?after_id=; message collection
- POST /conversations/{id}/messages {body}; message201
Message: id,conversation_id,sender_id,body,created_at,sender(public).
- GET /notifications?unread=1; notifications {id,type,title,body,target_type,target_id,read_at,created_at}
- POST /notifications/{id}/read; owner only
Messages and notifications are persisted in the database and polled every 5 seconds while the relevant screen is active.

## Moderation and preferences
- POST /reports {target_type:user|task|message|review|service,target_id,reason,details?}; report201
- POST /blocks {user_id}; toggle data {blocked:boolean}; block both directions prevents messages/applications/interests and feeds; prior conversations visible but cannot message
- GET /admin/overview; admin only {users,tasks,reports,disputes}
- GET /admin/reports; reports with reporter/target metadata
- PATCH /admin/reports/{id} {status:reviewed|dismissed,action:none|warn|suspend|remove_content,notes?}; audit logged
- GET /admin/disputes; disputes with task and participants
- PATCH /admin/disputes/{id} {resolution:cancel|resume,notes}; cancelled or in_progress + audit
- GET /admin/users; admin only public profiles + suspended_at
- PATCH /admin/users/{id} {suspended:boolean}; forbid self-suspension, revoke tokens when suspended
- Suspended users cannot login or use already-issued tokens.
- Risk score deterministic and explainable moderation heuristic (reports, upheld cases), not a trained AI prediction.
- Artisan task:escalate-cancellations escalates unanswered pending cancellation after48h; manually scheduled by operator (documented).

## Demo seed
Three fictional accounts only: client@task.test, worker@task.test, admin@task.test. Demo password `TaskDemo2026!` for each. Local demonstration data: 6 tasks, 4 services and example conversations. These fictional accounts are for local use only.
